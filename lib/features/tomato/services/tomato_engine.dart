import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/events/event_bus.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';
import 'package:my_dida/features/tomato/events/tomato_events.dart';
import 'package:my_dida/features/tomato/models/custom_tomato.dart';
import 'package:my_dida/features/tomato/models/tomato_config.dart';
import 'package:my_dida/features/tomato/models/tomato_record.dart';
import 'package:my_dida/features/tomato/models/tomato_ticker.dart';
import 'package:my_dida/features/tomato/repositories/custom_tomato_repository.dart';
import 'package:my_dida/features/tomato/repositories/tomato_record_repository.dart';

abstract class TomatoEngine {
  /// 初始化状态，加载配置项及自定义番茄钟数据
  Future<void>? get initialization;

  /// 状态流转或值变更流
  Stream<void> get stateChanges;

  // 状态属性只读暴露
  int get duration;

  int get totalDuration;

  TomatoStatus get status;

  bool get isRunning;

  bool get isPaused;

  int get completedTomatoCount;

  DateTime? get startTime;

  Task? get associatedTask;

  CustomTomato? get activeCustomTomato;

  List<CustomTomato> get customTomatoes;

  bool get isWakelockEnabled;

  int get immersivePageIndex;

  // Ticker 级别配置只读暴露
  int get focusMinutes;

  int get shortBreakMinutes;

  int get longBreakMinutes;

  int get longBreakInterval;

  bool get autoStartBreak;

  bool get autoStartFocus;

  bool get autoCompletedTask;

  // 控制指令方法
  void start();

  void pause();

  void resume();

  Future<void> abandon();

  void skipBreak();

  void selectFocus();

  void selectShortBreak();

  void selectLongBreak();

  void setAssociatedTask(Task? task);

  void setActiveCustomTomato(CustomTomato? tomato);

  Future<void> loadCustomTomatoes();

  Future<void> addCustomTomato(String name, int focusMinutes);

  Future<void> deleteCustomTomato(int id);

  Future<int> getCustomTomatoTodayMinutes(int customTomatoId);

  Future<Map<String, dynamic>> getCustomTomatoTotalStats(int customTomatoId);

  Future<void> updateSettings({
    int? focusMin,
    int? shortMin,
    int? longMin,
    int? interval,
    bool? autoBreak,
    bool? autoFocus,
    bool? autoComp,
  });

  Future<void> updateWakelockEnabled(bool enabled);

  Future<void> updateImmersivePageIndex(int index);

  Future<Map<String, dynamic>> getSummaryData(DateTime date);

  Future<List<TomatoRecord>> getWeeklyRecords(DateTime date);

  Future<List<TomatoRecord>> getMonthlyRecords(DateTime date);

  Future<List<TomatoRecord>> getAllRecords();

  Future<void> deleteRecord(int id);

  void dispose();
}

class TomatoEngineImpl with WidgetsBindingObserver implements TomatoEngine {
  TomatoEngineImpl({
    TomatoRecordRepository? tomatoRecordRepository,
    CustomTomatoRepository? customTomatoRepository,
    EventBus? eventBus,
    NotificationService? notificationService,
    ChecklistRepository? checklistRepository,
    TomatoTicker? ticker,
    Isar? isar,
  }) : _tomatoRecordRepository =
           tomatoRecordRepository ?? getIt<TomatoRecordRepository>(),
       _customTomatoRepository =
           customTomatoRepository ?? getIt<CustomTomatoRepository>(),
       _eventBus = eventBus ?? getIt<EventBus>(),
       _notificationService =
           notificationService ?? getIt<NotificationService>(),
       _checklistRepository =
           checklistRepository ?? getIt<ChecklistRepository>(),
       _isar = isar ?? getIt<Isar>() {
    _ticker = ticker ?? TomatoTicker();
    _tickerSubscription = _ticker.eventStream.listen(_handleTomatoEvent);
    _initializationFuture = _init();
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void>? _initializationFuture;

  @override
  Future<void>? get initialization => _initializationFuture;

  final _stateChangesController = StreamController<void>.broadcast();

  @override
  Stream<void> get stateChanges => _stateChangesController.stream;

  final TomatoRecordRepository _tomatoRecordRepository;
  final CustomTomatoRepository _customTomatoRepository;
  final EventBus _eventBus;
  final NotificationService _notificationService;
  final ChecklistRepository _checklistRepository;
  final Isar _isar;

  TomatoConfig _config = TomatoConfig();
  late final TomatoTicker _ticker;
  StreamSubscription<TomatoEvent>? _tickerSubscription;
  Timer? _timer;
  Task? _associatedTask;
  CustomTomato? _activeCustomTomato;
  List<CustomTomato> _customTomatoes = [];
  bool _isDisposed = false;

  DateTime? _lastTickTime;
  AppLifecycleState _lifecycleState = AppLifecycleState.resumed;
  bool _isCatchingUp = false;

  @override
  int get duration => _ticker.duration;

  @override
  int get totalDuration => _ticker.totalDuration;

  @override
  TomatoStatus get status => _ticker.status;

  @override
  bool get isRunning => _ticker.isRunning;

  @override
  bool get isPaused => _ticker.isPaused;

  @override
  int get completedTomatoCount => _ticker.completedTomatoCount;

  @override
  DateTime? get startTime => _ticker.startTime;

  @override
  Task? get associatedTask => _associatedTask;

  @override
  CustomTomato? get activeCustomTomato => _activeCustomTomato;

  @override
  List<CustomTomato> get customTomatoes => _customTomatoes;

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
  bool get autoStartBreak => _ticker.autoStartBreak;

  @override
  bool get autoStartFocus => _ticker.autoStartFocus;

  @override
  bool get autoCompletedTask => _ticker.autoCompletedTask;

  Future<void> _init() async {
    await loadCustomTomatoes();
    await _loadConfig();
  }

  void _notifyStateChanged() {
    if (!_isDisposed) {
      _stateChangesController.add(null);
    }
  }

  Future<void> _handleTomatoEvent(TomatoEvent event) async {
    if (event is TomatoTickEvent) {
      _notifyStateChanged();
    } else if (event is TomatoStatusChangedEvent) {
      _notifyStateChanged();
    } else if (event is TomatoFocusCompleteEvent) {
      _stopTimer();
      _cancelScheduledNotification();

      final record = TomatoRecord(
        taskId: _associatedTask?.id,
        customTomatoId: _activeCustomTomato?.id,
        taskName: _activeCustomTomato != null
            ? _activeCustomTomato!.name
            : _associatedTask?.name,
        categoryName: _activeCustomTomato != null
            ? '自定义番茄钟'
            : await _getChecklistName(_associatedTask?.checklistId),
        startTime: event.startTime,
        endTime: event.endTime,
        durationMinutes: event.durationMinutes,
      );
      await _tomatoRecordRepository.insert(record);

      if (autoCompletedTask && _associatedTask != null) {
        _eventBus.fire(TomatoTaskCompletedEvent(taskId: _associatedTask!.id));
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
    } else if (event is TomatoBreakCompleteEvent) {
      _stopTimer();
      _cancelScheduledNotification();

      if (!_isCatchingUp) {
        await _sendNotification('休息结束！', '是时候开始新一轮的专注了。');
      }

      if (_ticker.isRunning) {
        _startTimer();
        _scheduleCurrentSessionNotification();
      }
      _notifyStateChanged();
    } else if (event is TomatoAbandonEvent) {
      _stopTimer();
      _cancelScheduledNotification();

      final record = TomatoRecord(
        taskId: _associatedTask?.id,
        customTomatoId: _activeCustomTomato?.id,
        taskName: _activeCustomTomato != null
            ? _activeCustomTomato!.name
            : _associatedTask?.name,
        categoryName: _activeCustomTomato != null
            ? '自定义番茄钟'
            : await _getChecklistName(_associatedTask?.checklistId),
        startTime: event.startTime,
        endTime: event.endTime,
        durationMinutes: event.durationMinutes,
        isCompleted: false,
      );
      await _tomatoRecordRepository.insert(record);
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
      _activeCustomTomato = null;
      _ticker.updateSettings(focusMin: 25);
    }
    _notifyStateChanged();
  }

  @override
  Future<void> loadCustomTomatoes() async {
    _customTomatoes = await _customTomatoRepository.getAll();
    _notifyStateChanged();
  }

  @override
  Future<void> addCustomTomato(String name, int focusMinutes) async {
    final tomato = CustomTomato(name: name, focusMinutes: focusMinutes);
    await _customTomatoRepository.insert(tomato);
    await loadCustomTomatoes();
  }

  @override
  Future<void> deleteCustomTomato(int id) async {
    if (_activeCustomTomato?.id == id) {
      _activeCustomTomato = null;
      _ticker.updateSettings(focusMin: 25);
    }
    await _customTomatoRepository.deleteById(id);
    await loadCustomTomatoes();
  }

  @override
  void setActiveCustomTomato(CustomTomato? tomato) {
    _activeCustomTomato = tomato;
    if (tomato != null) {
      _ticker.updateSettings(focusMin: tomato.focusMinutes);
      _associatedTask = null;
    } else {
      _ticker.updateSettings(focusMin: 25);
    }
    _notifyStateChanged();
  }

  @override
  Future<int> getCustomTomatoTodayMinutes(int customTomatoId) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final records = await _tomatoRecordRepository.getRecordsInPeriod(
      start,
      end,
    );
    int total = 0;
    for (final r in records) {
      if (r.customTomatoId == customTomatoId && r.isCompleted) {
        total += r.durationMinutes;
      }
    }
    return total;
  }

  @override
  Future<Map<String, dynamic>> getCustomTomatoTotalStats(
    int customTomatoId,
  ) async {
    final records = await _tomatoRecordRepository.selectAll();
    int completedCount = 0;
    int totalMinutes = 0;
    for (final r in records) {
      if (r.customTomatoId == customTomatoId && r.isCompleted) {
        completedCount++;
        totalMinutes += r.durationMinutes;
      }
    }
    return {'completedCount': completedCount, 'totalMinutes': totalMinutes};
  }

  Future<void> _loadConfig() async {
    try {
      final existing = await _isar.tomatoConfigs.where().findFirst();
      if (existing != null) {
        _config = existing;
        _ticker.updateSettings(
          focusMin: _config.focusMinutes,
          shortMin: _config.shortBreakMinutes,
          longMin: _config.longBreakMinutes,
          interval: _config.longBreakInterval,
          autoBreak: _config.autoStartBreak,
          autoFocus: _config.autoStartFocus,
          autoComp: _config.autoCompletedTask,
        );
      } else {
        await _isar.writeTxn(() async {
          await _isar.tomatoConfigs.put(_config);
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
    bool? autoBreak,
    bool? autoFocus,
    bool? autoComp,
  }) async {
    final isActive = status != TomatoStatus.idle || isRunning;
    if (!isActive) {
      _stopTimer();
    }
    if (focusMin != null) _config.focusMinutes = focusMin;
    if (shortMin != null) _config.shortBreakMinutes = shortMin;
    if (longMin != null) _config.longBreakMinutes = longMin;
    if (interval != null) _config.longBreakInterval = interval;
    if (autoBreak != null) _config.autoStartBreak = autoBreak;
    if (autoFocus != null) _config.autoStartFocus = autoFocus;
    if (autoComp != null) _config.autoCompletedTask = autoComp;

    await _isar.writeTxn(() async {
      await _isar.tomatoConfigs.put(_config);
    });

    _ticker.updateSettings(
      focusMin: focusMin,
      shortMin: shortMin,
      longMin: longMin,
      interval: interval,
      autoBreak: autoBreak,
      autoFocus: autoFocus,
      autoComp: autoComp,
    );
    _notifyStateChanged();
  }

  @override
  Future<void> updateWakelockEnabled(bool enabled) async {
    _config.isWakelockEnabled = enabled;
    await _isar.writeTxn(() async {
      await _isar.tomatoConfigs.put(_config);
    });
    _notifyStateChanged();
  }

  @override
  Future<void> updateImmersivePageIndex(int index) async {
    _config.immersivePageIndex = index;
    await _isar.writeTxn(() async {
      await _isar.tomatoConfigs.put(_config);
    });
    _notifyStateChanged();
  }

  @override
  Future<Map<String, dynamic>> getSummaryData(DateTime date) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = DateTime(date.year, date.month, date.day, 23, 59, 59);
    final records = await _tomatoRecordRepository.getRecordsInPeriod(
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
  Future<List<TomatoRecord>> getWeeklyRecords(DateTime date) async {
    final start = date.subtract(Duration(days: date.weekday - 1));
    final weekStart = DateTime(start.year, start.month, start.day);
    final end = weekStart.add(
      const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
    );
    return _tomatoRecordRepository.getRecordsInPeriod(weekStart, end);
  }

  @override
  Future<List<TomatoRecord>> getMonthlyRecords(DateTime date) async {
    final start = DateTime(date.year, date.month);
    final nextMonth = date.month == 12
        ? DateTime(date.year + 1)
        : DateTime(date.year, date.month + 1);
    final end = nextMonth.subtract(const Duration(seconds: 1));
    return _tomatoRecordRepository.getRecordsInPeriod(start, end);
  }

  @override
  Future<List<TomatoRecord>> getAllRecords() async =>
      _tomatoRecordRepository.selectAll();

  @override
  Future<void> deleteRecord(int id) async {
    await _tomatoRecordRepository.deleteById(id);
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
        id: 888,
        title: title,
        body: body,
        notificationDetails: details,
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
    _lifecycleState = state;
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
    if (_ticker.status == TomatoStatus.focus) {
      _scheduleNotification('专注完成！', '太棒了，您完成了一个番茄钟。', triggerAt);
    } else if (_ticker.status == TomatoStatus.shortBreak ||
        _ticker.status == TomatoStatus.longBreak) {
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
      await _notificationService.plugin.zonedSchedule(
        id: 888,
        title: title,
        body: body,
        scheduledDate: _notificationService.toTzDateTime(triggerAt),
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
      );
    } catch (_) {
      // 忽略部分测试或平台不支持时的异常
    }
  }

  Future<void> _cancelScheduledNotification() async {
    try {
      await _notificationService.plugin.cancel(id: 888);
    } catch (_) {
      // 忽略异常
    }
  }

  @visibleForTesting
  set lastTickTimeForTesting(DateTime? time) => _lastTickTime = time;

  @visibleForTesting
  DateTime? get lastTickTimeForTesting => _lastTickTime;
}
