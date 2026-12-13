import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/events/event_bus.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/pomodoro/events/pomodoro_events.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_config.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_session_state.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_ticker.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_record_repository.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_repository.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';

/// 番茄钟有状态运行时：ticker 状态机、定时器秒级 tick、会话快照持久化、
/// 冷启动恢复、运行时通知调度、关联任务/预设管理、生命周期观察。
/// 对外 API 由 Facade 转发，此类不实现抽象接口。
class PomodoroSession with WidgetsBindingObserver {
  PomodoroSession({
    required PomodoroRecordRepository pomodoroRecordRepository,
    required PomodoroRepository pomodoroRepository,
    required EventBus eventBus,
    required NotificationService notificationService,
    required ChecklistRepository checklistRepository,
    required Isar isar,
    NotificationRepository? notificationRepository,
    PomodoroTicker? ticker,
  }) : _pomodoroRecordRepository = pomodoroRecordRepository,
       _pomodoroRepository = pomodoroRepository,
       _eventBus = eventBus,
       _notificationService = notificationService,
       _notificationRepository =
           notificationRepository ??
           (getIt.isRegistered<NotificationRepository>()
               ? getIt<NotificationRepository>()
               : null),
       _checklistRepository = checklistRepository,
       _isar = isar {
    _ticker = ticker ?? PomodoroTicker();
    _tickerSubscription = _ticker.eventStream.listen(_handlePomodoroEvent);
    _initializationFuture = _init();
    WidgetsBinding.instance.addObserver(this);
  }

  final PomodoroRecordRepository _pomodoroRecordRepository;
  final PomodoroRepository _pomodoroRepository;
  final EventBus _eventBus;
  final NotificationService _notificationService;
  final NotificationRepository? _notificationRepository;
  final ChecklistRepository _checklistRepository;
  final Isar _isar;

  Future<void>? _initializationFuture;
  final _stateChangesController = StreamController<void>.broadcast();

  late final PomodoroTicker _ticker;
  StreamSubscription<PomodoroEvent>? _tickerSubscription;
  Timer? _timer;
  Task? _associatedTask;
  Pomodoro? _activeCustomPomodoro;
  List<Pomodoro> _customPomodoros = [];
  bool _isDisposed = false;

  DateTime? _lastTickTime;
  bool _isCatchingUp = false;
  bool _restorationComplete = false;
  Future<void>? _latestPersist;

  /// 当前是否处于前台。前台只走倒计时结束后的即时提醒，不注册 zonedSchedule，
  /// 避免与即时提醒重复；切到后台时才为剩余时长注册一次定时提醒兜底。
  bool _isInForeground = true;

  // ----- 公开 getter -----

  Future<void>? get initialization => _initializationFuture;

  Stream<void> get stateChanges => _stateChangesController.stream;

  int get duration => _ticker.duration;

  int get totalDuration => _ticker.totalDuration;

  PomodoroStatus get status => _ticker.status;

  bool get isRunning => _ticker.isRunning;

  bool get isPaused => _ticker.isPaused;

  bool get awaitingNextPhase => _ticker.awaitingNextPhase;

  int get completedPomodoroCount => _ticker.completedPomodoroCount;

  DateTime? get startTime => _ticker.startTime;

  Task? get associatedTask => _associatedTask;

  Pomodoro? get activePomodoro => _activeCustomPomodoro;

  List<Pomodoro> get customPomodoros => _customPomodoros;

  int get focusMinutes => _ticker.focusMinutes;

  int get shortBreakMinutes => _ticker.shortBreakMinutes;

  int get longBreakMinutes => _ticker.longBreakMinutes;

  int get longBreakInterval => _ticker.longBreakInterval;

  bool get autoCompletedTask => _ticker.autoCompletedTask;

  // ----- 初始化 -----

  Future<void> _init() async {
    _customPomodoros = await _pomodoroRepository.getAll();
    await _loadInitialConfig();
    await _restoreSession();
    _restorationComplete = true;
    _notifyStateChanged();
  }

  /// 从 Isar 读入初始配置并同步到 ticker；无记录时写入默认值。
  Future<void> _loadInitialConfig() async {
    try {
      final existing = await _isar.pomodoroConfigs.where().findFirst();
      if (existing != null) {
        _ticker.updateSettings(
          focusMin: existing.focusMinutes,
          shortMin: existing.shortBreakMinutes,
          longMin: existing.longBreakMinutes,
          interval: existing.longBreakInterval,
          autoComp: existing.autoCompletedTask,
        );
      } else {
        await _isar.writeTxn(() async {
          await _isar.pomodoroConfigs.put(PomodoroConfig());
        });
      }
    } catch (_) {
      // 忽略部分测试环境下未注册该 Schema 时的异常
    }
  }

  // ----- 状态变更与持久化 -----

  void _notifyStateChanged() {
    if (!_isDisposed) {
      _stateChangesController.add(null);
      _latestPersist = _persistSession();
    }
  }

  /// 持久化当前会话快照；会话彻底空闲时删除记录。
  Future<void> _persistSession() async {
    if (!_restorationComplete || _isDisposed) return;
    try {
      final state = PomodoroSessionState(
        statusIndex: status.index,
        isRunning: isRunning,
        isPaused: isPaused,
        awaitingNextPhase: awaitingNextPhase,
        remainingSeconds: duration,
        totalSeconds: totalDuration,
        completedPomodoroCount: completedPomodoroCount,
        startTime: startTime,
        lastTickTime: _lastTickTime,
        activePomodoroId: _activeCustomPomodoro?.id,
        associatedTaskId: _associatedTask?.id,
        focusMinutes: focusMinutes,
        shortBreakMinutes: shortBreakMinutes,
        longBreakMinutes: longBreakMinutes,
        longBreakInterval: longBreakInterval,
        autoCompletedTask: autoCompletedTask,
      );
      await _isar.writeTxn(() async {
        if (state.isCleared()) {
          await _isar.pomodoroSessionStates.delete(1);
        } else {
          await _isar.pomodoroSessionStates.put(state);
        }
      });
    } catch (_) {
      // 忽略未注册 Schema 或写入异常
    }
  }

  /// 冷启动恢复：从快照重建计时状态。运行中且未暂停时按墙上时间
  /// 从阶段开启时刻补时，越过阶段终点则触发完整完成流程。
  Future<void> _restoreSession() async {
    try {
      final snapshot = await _isar.pomodoroSessionStates.get(1);
      if (snapshot == null || snapshot.isCleared()) return;

      _ticker.updateSettings(
        focusMin: snapshot.focusMinutes,
        shortMin: snapshot.shortBreakMinutes,
        longMin: snapshot.longBreakMinutes,
        interval: snapshot.longBreakInterval,
        autoComp: snapshot.autoCompletedTask,
      );

      final runningNotPaused = snapshot.isRunning && !snapshot.isPaused;
      _ticker.restore(
        status: snapshot.statusValue(),
        isRunning: snapshot.isRunning,
        isPaused: snapshot.isPaused,
        awaitingNextPhase: snapshot.awaitingNextPhase,
        remainingSeconds: runningNotPaused
            ? snapshot.totalSeconds
            : snapshot.remainingSeconds,
        totalSeconds: snapshot.totalSeconds,
        completedPomodoroCount: snapshot.completedPomodoroCount,
        startTime: snapshot.startTime,
      );

      _activeCustomPomodoro = snapshot.activePomodoroId == null
          ? null
          : _customPomodoros
                .where((p) => p.id == snapshot.activePomodoroId)
                .firstOrNull;
      _associatedTask = await _resolveTask(snapshot.associatedTaskId);

      if (runningNotPaused) {
        _lastTickTime = snapshot.startTime ?? snapshot.lastTickTime;
        _performTick();
        if (isRunning && !isPaused) {
          _startTimer();
          _scheduleCurrentSessionNotification();
        }
      } else {
        _lastTickTime = snapshot.lastTickTime;
      }
    } catch (_) {
      // 忽略未注册 Schema 或读取异常
    }
  }

  Future<Task?> _resolveTask(int? taskId) async {
    if (taskId == null) return null;
    try {
      if (getIt.isRegistered<TaskRepository>()) {
        return await getIt<TaskRepository>().selectById(taskId);
      }
    } catch (_) {
      // 任务可能已被删除或仓储未注册
    }
    return null;
  }

  // ----- Timer / Tick -----

  void _startTimer() {
    _lastTickTime = DateTime.now();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _performTick();
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
    _lastTickTime = null;
  }

  void _performTick() {
    if (_lastTickTime == null) return;
    final now = DateTime.now();
    final elapsed = now.difference(_lastTickTime!).inSeconds;
    if (elapsed >= 1) {
      // 仅推进整秒，保留亚秒余量，避免每次嘀嗒截断 <1s 导致倒计时累计慢于墙上时间，
      // 进而出现系统定时提醒先响、UI 倒计时后归零的“提前提醒”现象。
      _lastTickTime = _lastTickTime!.add(Duration(seconds: elapsed));
      if (elapsed > 1) {
        _isCatchingUp = true;
      }
      try {
        _ticker.tick(elapsed);
      } finally {
        _isCatchingUp = false;
      }
    }
  }

  // ----- 事件处理 -----

  Future<void> _handlePomodoroEvent(PomodoroEvent event) async {
    // 事件在 _performTick 内同步派发，进入本方法时 _isCatchingUp 仍保持 true；
    // 必须在第一个 await 前快照到局部变量，否则 finally 重置后异步续集会误读为 false，
    // 导致后台补时跨阶段完成时又补发一条即时提醒。
    final wasCatchingUp = _isCatchingUp;
    if (event is PomodoroTickEvent) {
      _notifyStateChanged();
    } else if (event is PomodoroStatusChangedEvent) {
      _notifyStateChanged();
    } else if (event is PomodoroFocusCompleteEvent) {
      _stopTimer();
      await _cancelScheduledNotification();

      final record = PomodoroRecord(
        taskId: _associatedTask?.id,
        pomodoroId: _activeCustomPomodoro?.id,
        taskName: _activeCustomPomodoro != null
            ? _activeCustomPomodoro!.name
            : _associatedTask?.name,
        categoryName: _activeCustomPomodoro != null
            ? '自定义番茄钟'
            : await _getChecklistName(_associatedTask?.checklistId),
        startTime: event.startTime,
        endTime: event.endTime,
        durationMinutes: event.durationMinutes,
      );
      await _pomodoroRecordRepository.insert(record);

      if (autoCompletedTask && _associatedTask != null) {
        _eventBus.fire(PomodoroTaskCompletedEvent(taskId: _associatedTask!.id));
        _associatedTask = null;
      }

      if (!wasCatchingUp && !event.isEarly) {
        await _sendNotification('专注完成！', '太棒了，您完成了一个番茄钟。');
      }

      if (_ticker.isRunning) {
        _startTimer();
        _scheduleCurrentSessionNotification();
      }
      _notifyStateChanged();
    } else if (event is PomodoroBreakCompleteEvent) {
      _stopTimer();
      await _cancelScheduledNotification();

      if (!wasCatchingUp) {
        await _sendNotification('休息结束！', '是时候开始新一轮的专注了。');
      }

      if (_ticker.isRunning) {
        _startTimer();
        _scheduleCurrentSessionNotification();
      }
      _notifyStateChanged();
    } else if (event is PomodoroAbandonEvent) {
      _stopTimer();
      await _cancelScheduledNotification();

      // 不足 5 分钟的放弃不保存记录
      final elapsedSeconds = event.endTime
          .difference(event.startTime)
          .inSeconds;
      if (elapsedSeconds >= 5 * 60) {
        final record = PomodoroRecord(
          taskId: _associatedTask?.id,
          pomodoroId: _activeCustomPomodoro?.id,
          taskName: _activeCustomPomodoro != null
              ? _activeCustomPomodoro!.name
              : _associatedTask?.name,
          categoryName: _activeCustomPomodoro != null
              ? '自定义番茄钟'
              : await _getChecklistName(_associatedTask?.checklistId),
          startTime: event.startTime,
          endTime: event.endTime,
          durationMinutes: event.durationMinutes,
          isCompleted: false,
        );
        await _pomodoroRecordRepository.insert(record);
      }
      _notifyStateChanged();
    }
  }

  Future<String?> _getChecklistName(int? checklistId) async {
    if (checklistId == null) return null;
    try {
      final checklist = await _checklistRepository.selectById(checklistId);
      return checklist?.name;
    } catch (_) {
      return null;
    }
  }

  // ----- 运行时操作 -----

  void start() {
    _ticker.start();
    _startTimer();
    _scheduleCurrentSessionNotification();
    _notifyStateChanged();
  }

  void pause() {
    _ticker.pause();
    _stopTimer();
    _cancelScheduledNotification();
    _notifyStateChanged();
  }

  void resume() {
    _ticker.resume();
    _startTimer();
    _scheduleCurrentSessionNotification();
    _notifyStateChanged();
  }

  Future<void> abandon() async {
    _ticker.abandon();
  }

  void finishFocusEarly() {
    _ticker.finishFocusEarly();
  }

  void skipBreak() {
    _ticker.skipBreak();
    _stopTimer();
    _cancelScheduledNotification();
    _notifyStateChanged();
  }

  void selectFocus() {
    _ticker.selectFocus();
    _notifyStateChanged();
  }

  void selectShortBreak() {
    _ticker.selectShortBreak();
    _notifyStateChanged();
  }

  void selectLongBreak() {
    _ticker.selectLongBreak();
    _notifyStateChanged();
  }

  void setAssociatedTask(Task? task) {
    _associatedTask = task;
    if (task != null) {
      _activeCustomPomodoro = null;
      _ticker.updateSettings(focusMin: 25);
    }
    _notifyStateChanged();
  }

  void setActivePomodoro(Pomodoro? pomodoro) {
    _activeCustomPomodoro = pomodoro;
    if (pomodoro != null) {
      _ticker.updateSettings(focusMin: pomodoro.focusMinutes);
      _associatedTask = null;
    } else {
      _ticker.updateSettings(focusMin: 25);
    }
    _notifyStateChanged();
  }

  // ----- Facade 协调入口（供 Facade 在 updateSettings / deletePomodoro 等场景调用）-----

  /// 应用运行时配置到 ticker，不持久化 Isar（持久化由 ConfigService 负责）。
  void applyRuntimeSettings({
    int? focusMin,
    int? shortMin,
    int? longMin,
    int? interval,
    bool? autoComp,
  }) {
    final isActive = status != PomodoroStatus.idle || isRunning;
    if (!isActive) {
      _stopTimer();
    }
    _ticker.updateSettings(
      focusMin: focusMin,
      shortMin: shortMin,
      longMin: longMin,
      interval: interval,
      autoComp: autoComp,
    );
  }

  /// 更新预设列表（ConfigService 执行 loadPomodoros 后由 Facade 推送）。
  void updatePomodorosList(List<Pomodoro> pomodoros) {
    _customPomodoros = pomodoros;
  }

  /// 如果当前激活的预设 id 为 deletedId，则清空并回退到默认 25 分钟。
  void clearIfActivePomodoro(int deletedId) {
    if (_activeCustomPomodoro?.id == deletedId) {
      _activeCustomPomodoro = null;
      _ticker.updateSettings(focusMin: 25);
    }
  }

  /// 如果当前激活的预设 id 为 updatedId，且 focusMinutes 变更，则同步 ticker。
  void syncActivePomodoroFocusMinutes(int updatedId, int focusMinutes) {
    if (_activeCustomPomodoro?.id == updatedId) {
      _ticker.updateSettings(focusMin: focusMinutes);
    }
  }

  // ----- 通知 -----

  Future<int> get _pomodoroNotificationId async =>
      (await _notificationRepository?.getOrCreatePomodoroNotification())?.id ??
      888;

  Future<void> _scheduleCurrentSessionNotification() async {
    // 前台只走倒计时结束后的即时提醒（_sendNotification），不再注册 zonedSchedule，
    // 避免系统定时提醒与即时提醒同时出现造成重复。
    if (_isInForeground) return;
    // 先取消上一条再调度新的，避免并发读写同一通知 ID 导致取消/调度顺序错乱。
    await _cancelScheduledNotification();
    if (!_ticker.isRunning || _ticker.isPaused) return;

    final triggerAt = DateTime.now().add(Duration(seconds: _ticker.duration));
    if (_ticker.status == PomodoroStatus.focus) {
      _scheduleNotification('专注完成！', '太棒了，您完成了一个番茄钟。', triggerAt);
    } else if (_ticker.status == PomodoroStatus.shortBreak ||
        _ticker.status == PomodoroStatus.longBreak) {
      _scheduleNotification('休息结束！', '是时候开始新一轮的专注了。', triggerAt);
    }
  }

  Future<void> _scheduleNotification(
    String title,
    String body,
    DateTime triggerAt,
  ) async {
    try {
      final canNotify = await _notificationService
          .ensureNotificationPermission();
      if (!canNotify) {
        return;
      }

      final scheduleMode = await _notificationService.resolveScheduleMode();
      await _notificationService.scheduleNotification(
        id: await _pomodoroNotificationId,
        title: title,
        body: body,
        scheduledDate: triggerAt,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'pomodoro_reminders',
            '番茄钟提醒',
            channelDescription: '番茄工作法阶段流转提醒',
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
        androidScheduleMode: scheduleMode,
        payload: 'pomodoro:${await _pomodoroNotificationId}',
      );
    } catch (_) {
      // 忽略部分测试或平台不支持时的异常
    }
  }

  Future<void> _cancelScheduledNotification() async {
    try {
      await _notificationService.cancelNotification(
        id: await _pomodoroNotificationId,
      );
    } catch (_) {
      // 忽略异常
    }
  }

  Future<void> _sendNotification(String title, String body) async {
    try {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'pomodoro_reminders',
          '番茄钟提醒',
          channelDescription: '番茄工作法阶段流转提醒',
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      );
      await _notificationService.showNotification(
        id: await _pomodoroNotificationId,
        title: title,
        body: body,
        notificationDetails: details,
        payload: 'pomodoro:${await _pomodoroNotificationId}',
      );
    } catch (_) {
      // 忽略通知发送失败
    }
  }

  // ----- 生命周期 -----

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isInForeground = true;
      // 回到前台：先取消后台注册的定时提醒（已响则为无操作），再按墙上时间补时。
      // 若补时跨越阶段终点，catch-up 标记会抑制即时提醒，避免与后台已发提醒重复。
      _cancelScheduledNotification();
      if (isRunning && !isPaused && _lastTickTime != null) {
        _performTick();
      }
    } else {
      _isInForeground = false;
      // 切到后台：为剩余时长注册一次定时提醒兜底，保证 App 挂起或被杀时仍能响铃。
      _scheduleCurrentSessionNotification();
    }
  }

  void dispose() {
    _isDisposed = true;
    _stopTimer();
    _cancelScheduledNotification();
    _tickerSubscription?.cancel();
    _ticker.dispose();
    _stateChangesController.close();
    WidgetsBinding.instance.removeObserver(this);
  }

  // ----- 测试辅助 -----

  @visibleForTesting
  set lastTickTimeForTesting(DateTime? time) => _lastTickTime = time;

  @visibleForTesting
  DateTime? get lastTickTimeForTesting => _lastTickTime;

  @visibleForTesting
  Future<void> get persistFuture => _latestPersist ?? Future<void>.value();
}
