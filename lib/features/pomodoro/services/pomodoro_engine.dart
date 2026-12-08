import 'dart:async';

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
import 'package:my_dida/features/pomodoro/services/pomodoro_engine_interfaces.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';

abstract class PomodoroEngine
    implements
        PomodoroSessionController,
        PomodoroSettings,
        PomodoroHistoryQuery {}

class PomodoroEngineImpl with WidgetsBindingObserver implements PomodoroEngine {
  PomodoroEngineImpl({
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

  Future<void>? _initializationFuture;

  @override
  Future<void>? get initialization => _initializationFuture;

  final _stateChangesController = StreamController<void>.broadcast();

  @override
  Stream<void> get stateChanges => _stateChangesController.stream;

  final PomodoroRecordRepository _pomodoroRecordRepository;
  final PomodoroRepository _pomodoroRepository;
  final EventBus _eventBus;
  final NotificationService _notificationService;
  final NotificationRepository? _notificationRepository;

  Future<int> get _pomodoroNotificationId async =>
      (await _notificationRepository?.getOrCreatePomodoroNotification())?.id ??
      888;
  final ChecklistRepository _checklistRepository;
  final Isar _isar;

  PomodoroConfig _config = PomodoroConfig();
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

  @override
  int get duration => _ticker.duration;

  @override
  int get totalDuration => _ticker.totalDuration;

  @override
  PomodoroStatus get status => _ticker.status;

  @override
  bool get isRunning => _ticker.isRunning;

  @override
  bool get isPaused => _ticker.isPaused;

  @override
  bool get awaitingNextPhase => _ticker.awaitingNextPhase;

  @override
  int get completedPomodoroCount => _ticker.completedPomodoroCount;

  @override
  DateTime? get startTime => _ticker.startTime;

  @override
  Task? get associatedTask => _associatedTask;

  @override
  Pomodoro? get activePomodoro => _activeCustomPomodoro;

  @override
  List<Pomodoro> get customPomodoros => _customPomodoros;

  @override
  bool get isWakelockEnabled => _config.isWakelockEnabled;

  @override
  int get immersivePageIndex => _config.immersivePageIndex;

  @override
  int get focusMinutes => _ticker.focusMinutes;

  @override
  int get shortBreakMinutes => _ticker.shortBreakMinutes;

  @override
  int get longBreakMinutes => _ticker.longBreakMinutes;

  @override
  int get longBreakInterval => _ticker.longBreakInterval;

  @override
  bool get autoCompletedTask => _ticker.autoCompletedTask;

  Future<void> _init() async {
    await loadPomodoros();
    await _loadConfig();
    await _restoreSession();
    _restorationComplete = true;
    _notifyStateChanged();
  }

  void _notifyStateChanged() {
    if (!_isDisposed) {
      _stateChangesController.add(null);
      _latestPersist = _persistSession();
    }
  }

  /// 持久化当前会话快照；会话彻底空闲时删除记录。
  /// 仅在恢复完成后写入，避免初始化阶段用默认状态覆盖已保存的会话。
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

      // 先恢复配置：ticker 处于空闲态，updateSettings 不会覆盖运行时状态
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
        // 运行中时从阶段总时长开始，随后由补时扣除墙上时间，
        // 保证剩余时间 = 总时长 - (当前时间 - 阶段开启时间)。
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
        _performTick(); // 墙上时间补时；越过终点则推进到完成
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

  Future<void> _handlePomodoroEvent(PomodoroEvent event) async {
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

      if (!_isCatchingUp) {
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

      if (!_isCatchingUp) {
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
      _notifyStateChanged();
    }
  }

  void _startTimer() {
    _lastTickTime = DateTime.now();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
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
      _lastTickTime = now;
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

  @override
  void start() {
    _ticker.start();
    _startTimer();
    _scheduleCurrentSessionNotification();
    _notifyStateChanged();
  }

  @override
  void pause() {
    _ticker.pause();
    _stopTimer();
    _cancelScheduledNotification();
    _notifyStateChanged();
  }

  @override
  void resume() {
    _ticker.resume();
    _startTimer();
    _scheduleCurrentSessionNotification();
    _notifyStateChanged();
  }

  @override
  Future<void> abandon() async {
    _ticker.abandon();
  }

  @override
  void skipBreak() {
    _ticker.skipBreak();
    _stopTimer();
    _cancelScheduledNotification();
    _notifyStateChanged();
  }

  @override
  void selectFocus() {
    _ticker.selectFocus();
    _notifyStateChanged();
  }

  @override
  void selectShortBreak() {
    _ticker.selectShortBreak();
    _notifyStateChanged();
  }

  @override
  void selectLongBreak() {
    _ticker.selectLongBreak();
    _notifyStateChanged();
  }

  @override
  void setAssociatedTask(Task? task) {
    _associatedTask = task;
    if (task != null) {
      _activeCustomPomodoro = null;
      _ticker.updateSettings(focusMin: 25);
    }
    _notifyStateChanged();
  }

  @override
  Future<void> loadPomodoros() async {
    _customPomodoros = await _pomodoroRepository.getAll();
    _notifyStateChanged();
  }

  @override
  Future<void> addPomodoro(String name, int focusMinutes) async {
    final pomodoro = Pomodoro(name: name, focusMinutes: focusMinutes);
    await _pomodoroRepository.insert(pomodoro);
    await loadPomodoros();
  }

  @override
  Future<void> deletePomodoro(int id) async {
    if (_activeCustomPomodoro?.id == id) {
      _activeCustomPomodoro = null;
      _ticker.updateSettings(focusMin: 25);
    }
    await _pomodoroRepository.deleteById(id);
    await loadPomodoros();
  }

  @override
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

  @override
  Future<int> getPomodoroTodayMinutes(int pomodoroId) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final records = await _pomodoroRecordRepository.getRecordsInPeriod(
      start,
      end,
    );
    int total = 0;
    for (final r in records) {
      if (r.pomodoroId == pomodoroId && r.isCompleted) {
        total += r.durationMinutes;
      }
    }
    return total;
  }

  @override
  Future<Map<String, dynamic>> getPomodoroTotalStats(int pomodoroId) async {
    final records = await _pomodoroRecordRepository.selectAll();
    int completedCount = 0;
    int totalMinutes = 0;
    for (final r in records) {
      if (r.pomodoroId == pomodoroId && r.isCompleted) {
        completedCount++;
        totalMinutes += r.durationMinutes;
      }
    }
    return {'completedCount': completedCount, 'totalMinutes': totalMinutes};
  }

  @override
  Future<List<PomodoroRecord>> getPomodoroRecords(int pomodoroId) =>
      _pomodoroRecordRepository.getByPomodoroId(pomodoroId);

  @override
  Future<void> addRecord(PomodoroRecord record) async {
    await _pomodoroRecordRepository.insert(record);
    _notifyStateChanged();
  }

  Future<void> _loadConfig() async {
    try {
      final existing = await _isar.pomodoroConfigs.where().findFirst();
      if (existing != null) {
        _config = existing;
        _ticker.updateSettings(
          focusMin: _config.focusMinutes,
          shortMin: _config.shortBreakMinutes,
          longMin: _config.longBreakMinutes,
          interval: _config.longBreakInterval,
          autoComp: _config.autoCompletedTask,
        );
      } else {
        await _isar.writeTxn(() async {
          await _isar.pomodoroConfigs.put(_config);
        });
      }
      _notifyStateChanged();
    } catch (_) {
      // 忽略部分测试环境下未注册该 Schema 时的异常
    }
  }

  @override
  Future<void> updateSettings({
    int? focusMin,
    int? shortMin,
    int? longMin,
    int? interval,
    bool? autoComp,
  }) async {
    final isActive = status != PomodoroStatus.idle || isRunning;
    if (!isActive) {
      _stopTimer();
    }
    if (focusMin != null) _config.focusMinutes = focusMin;
    if (shortMin != null) _config.shortBreakMinutes = shortMin;
    if (longMin != null) _config.longBreakMinutes = longMin;
    if (interval != null) _config.longBreakInterval = interval;
    if (autoComp != null) _config.autoCompletedTask = autoComp;

    await _isar.writeTxn(() async {
      await _isar.pomodoroConfigs.put(_config);
    });

    _ticker.updateSettings(
      focusMin: focusMin,
      shortMin: shortMin,
      longMin: longMin,
      interval: interval,
      autoComp: autoComp,
    );
    _notifyStateChanged();
  }

  @override
  Future<void> updateWakelockEnabled(bool enabled) async {
    _config.isWakelockEnabled = enabled;
    await _isar.writeTxn(() async {
      await _isar.pomodoroConfigs.put(_config);
    });
    _notifyStateChanged();
  }

  @override
  Future<void> updateImmersivePageIndex(int index) async {
    _config.immersivePageIndex = index;
    await _isar.writeTxn(() async {
      await _isar.pomodoroConfigs.put(_config);
    });
    _notifyStateChanged();
  }

  @override
  Future<Map<String, dynamic>> getSummaryData(DateTime date) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = DateTime(date.year, date.month, date.day, 23, 59, 59);
    final records = await _pomodoroRecordRepository.getRecordsInPeriod(
      start,
      end,
    );

    int completedCount = 0;
    int totalMinutes = 0;
    for (final r in records) {
      if (r.isCompleted) {
        completedCount++;
        totalMinutes += r.durationMinutes;
      }
    }
    return {
      'completedCount': completedCount,
      'totalMinutes': totalMinutes,
      'records': records,
    };
  }

  @override
  Future<List<PomodoroRecord>> getWeeklyRecords(DateTime date) async {
    final start = date.subtract(Duration(days: date.weekday - 1));
    final weekStart = DateTime(start.year, start.month, start.day);
    final end = weekStart.add(
      const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
    );
    return _pomodoroRecordRepository.getRecordsInPeriod(weekStart, end);
  }

  @override
  Future<List<PomodoroRecord>> getMonthlyRecords(DateTime date) async {
    final start = DateTime(date.year, date.month);
    final nextMonth = date.month == 12
        ? DateTime(date.year + 1)
        : DateTime(date.year, date.month + 1);
    final end = nextMonth.subtract(const Duration(seconds: 1));
    return _pomodoroRecordRepository.getRecordsInPeriod(start, end);
  }

  @override
  Future<List<PomodoroRecord>> getAllRecords() async =>
      _pomodoroRecordRepository.selectAll();

  @override
  Future<void> deleteRecord(int id) async {
    await _pomodoroRecordRepository.deleteById(id);
    _notifyStateChanged();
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
      await _notificationService.plugin.show(
        id: await _pomodoroNotificationId,
        title: title,
        body: body,
        notificationDetails: details,
        payload: 'pomodoro:${await _pomodoroNotificationId}',
      );
    } catch (e) {
      // 忽略通知发送失败
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stopTimer();
    _cancelScheduledNotification();
    _tickerSubscription?.cancel();
    _ticker.dispose();
    _stateChangesController.close();
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (isRunning && !isPaused && _lastTickTime != null) {
        _performTick();
      }
    }
  }

  void _scheduleCurrentSessionNotification() {
    _cancelScheduledNotification();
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
      await _notificationService.plugin.cancel(
        id: await _pomodoroNotificationId,
      );
    } catch (_) {
      // 忽略异常
    }
  }

  @visibleForTesting
  set lastTickTimeForTesting(DateTime? time) => _lastTickTime = time;

  @visibleForTesting
  DateTime? get lastTickTimeForTesting => _lastTickTime;

  /// 最近一次会话快照写入（或删除）的 Future，便于测试等待持久化落盘。
  @visibleForTesting
  Future<void> get persistFuture => _latestPersist ?? Future<void>.value();
}
