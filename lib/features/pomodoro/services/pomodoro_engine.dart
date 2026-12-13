import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/events/event_bus.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_ticker.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_record_repository.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_repository.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_config_service.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_engine_interfaces.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_record_stats.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_session.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';

abstract class PomodoroEngine
    implements
        PomodoroSessionController,
        PomodoroSettings,
        PomodoroHistoryQuery {}

/// 番茄钟运行时 Facade：组合 [PomodoroSession]（有状态）与 [PomodoroConfigService]（无状态），
/// 对外保持 [PomodoroEngine] 完整接口不变。内部协调 updateSettings 写入顺序
/// 及预设 CRUD 对运行时的影响。
class PomodoroEngineImpl implements PomodoroEngine {
  PomodoroEngineImpl({required this.session, required this.configService});

  PomodoroEngineImpl.dependencies({
    required PomodoroRecordRepository pomodoroRecordRepository,
    required PomodoroRepository pomodoroRepository,
    required EventBus eventBus,
    required NotificationService notificationService,
    required ChecklistRepository checklistRepository,
    required Isar isar,
    NotificationRepository? notificationRepository,
    PomodoroTicker? ticker,
  }) : session = PomodoroSession(
         pomodoroRecordRepository: pomodoroRecordRepository,
         pomodoroRepository: pomodoroRepository,
         eventBus: eventBus,
         notificationService: notificationService,
         checklistRepository: checklistRepository,
         isar: isar,
         notificationRepository: notificationRepository,
         ticker: ticker,
       ),
       configService = PomodoroConfigService(
         pomodoroRecordRepository: pomodoroRecordRepository,
         pomodoroRepository: pomodoroRepository,
         isar: isar,
       );

  final PomodoroSession session;
  final PomodoroConfigService configService;

  // ----- Session init 协调（等待双方初始化完成）-----

  @override
  Future<void>? get initialization {
    final s = session.initialization;
    final c = configService.initialization;
    if (s == null && identical(c, Future<void>.value())) return null;
    return Future.wait([s ?? Future<void>.value(), c]);
  }

  // ----- Session stateChanges（Facade 自己不持有 stream，转发 Session 的）-----

  @override
  Stream<void> get stateChanges => session.stateChanges;

  // ----- Session getter 转发 -----

  @override
  int get duration => session.duration;

  @override
  int get totalDuration => session.totalDuration;

  @override
  PomodoroStatus get status => session.status;

  @override
  bool get isRunning => session.isRunning;

  @override
  bool get isPaused => session.isPaused;

  @override
  bool get awaitingNextPhase => session.awaitingNextPhase;

  @override
  int get completedPomodoroCount => session.completedPomodoroCount;

  @override
  DateTime? get startTime => session.startTime;

  @override
  Task? get associatedTask => session.associatedTask;

  @override
  Pomodoro? get activePomodoro => session.activePomodoro;

  @override
  int get focusMinutes => session.focusMinutes;

  @override
  int get shortBreakMinutes => session.shortBreakMinutes;

  @override
  int get longBreakMinutes => session.longBreakMinutes;

  @override
  int get longBreakInterval => session.longBreakInterval;

  @override
  bool get autoCompletedTask => session.autoCompletedTask;

  // ----- ConfigService getter 转发 -----

  @override
  List<Pomodoro> get customPomodoros => session.customPomodoros;

  @override
  bool get isWakelockEnabled => configService.wakelockEnabled;

  @override
  int get immersivePageIndex => configService.immersivePageIndex;

  // ----- Session 运行时操作转发 -----

  @override
  void start() => session.start();

  @override
  void pause() => session.pause();

  @override
  void resume() => session.resume();

  @override
  Future<void> abandon() => session.abandon();

  @override
  void finishFocusEarly() => session.finishFocusEarly();

  @override
  void skipBreak() => session.skipBreak();

  @override
  void selectFocus() => session.selectFocus();

  @override
  void selectShortBreak() => session.selectShortBreak();

  @override
  void selectLongBreak() => session.selectLongBreak();

  @override
  void setAssociatedTask(Task? task) => session.setAssociatedTask(task);

  @override
  void setActivePomodoro(Pomodoro? pomodoro) =>
      session.setActivePomodoro(pomodoro);

  // ----- 预设 CRUD（ConfigService + Session 协调）-----

  @override
  Future<void> loadPomodoros() async {
    final list = await configService.loadPomodoros();
    session.updatePomodorosList(list);
  }

  @override
  Future<void> addPomodoro(String name, int focusMinutes) async {
    await configService.addPomodoro(name, focusMinutes);
    await loadPomodoros();
  }

  @override
  Future<void> deletePomodoro(int id) async {
    session.clearIfActivePomodoro(id);
    await configService.deletePomodoro(id);
    await loadPomodoros();
  }

  @override
  Future<void> updatePomodoro(int id, {String? name, int? focusMinutes}) async {
    final updated = await configService.updatePomodoro(
      id,
      name: name,
      focusMinutes: focusMinutes,
    );
    if (updated != null && focusMinutes != null) {
      session.syncActivePomodoroFocusMinutes(id, focusMinutes);
    }
    await loadPomodoros();
  }

  // ----- 历史查询（ConfigService 委托）-----

  @override
  Future<int> getPomodoroTodayMinutes(int pomodoroId) async =>
      await configService.getPomodoroTodayMinutes(pomodoroId);

  @override
  Future<PomodoroPresetStats> getPomodoroPresetStats(int pomodoroId) =>
      configService.getPomodoroPresetStats(pomodoroId);

  @override
  Future<List<PomodoroRecord>> getCompletedPomodoroRecords(int pomodoroId) =>
      configService.getCompletedPomodoroRecords(pomodoroId);

  @override
  Future<void> addRecord(PomodoroRecord record) async {
    await configService.addRecord(record);
  }

  @override
  Future<PomodoroPeriodSummary> getDaySummary(DateTime date) =>
      configService.getDaySummary(date);

  @override
  Future<PomodoroPeriodSummary> getWeekSummary(DateTime date) =>
      configService.getWeekSummary(date);

  @override
  Future<PomodoroPeriodSummary> getMonthSummary(DateTime date) =>
      configService.getMonthSummary(date);

  @override
  Future<PomodoroPeriodSummary> getAllSummary() =>
      configService.getAllSummary();

  @override
  Future<void> deleteRecord(int id) async {
    await configService.deleteRecord(id);
  }

  // ----- Config 写操作（Facade 协调 Isar 持久化 + Session 运行时更新）-----

  @override
  Future<void> updateSettings({
    int? focusMin,
    int? shortMin,
    int? longMin,
    int? interval,
    bool? autoComp,
  }) async {
    // 1. Isar 持久化
    await configService.updateConfig(
      focusMin: focusMin,
      shortMin: shortMin,
      longMin: longMin,
      interval: interval,
      autoComp: autoComp,
    );
    // 2. ticker 运行时更新（原实现先停再更新 Session 负责 apply 内的 stop 逻辑）
    session.applyRuntimeSettings(
      focusMin: focusMin,
      shortMin: shortMin,
      longMin: longMin,
      interval: interval,
      autoComp: autoComp,
    );
  }

  @override
  Future<void> updateWakelockEnabled(bool enabled) async {
    await configService.updateWakelockEnabled(enabled);
  }

  @override
  Future<void> updateImmersivePageIndex(int index) async {
    await configService.updateImmersivePageIndex(index);
  }

  // ----- WidgetsBindingObserver 转发（Session 实现，Facade 直接委托）-----

  void didChangeAppLifecycleState(AppLifecycleState state) {
    session.didChangeAppLifecycleState(state);
  }

  // ----- 测试辅助转发 -----

  @visibleForTesting
  set lastTickTimeForTesting(DateTime? time) =>
      session.lastTickTimeForTesting = time;

  @visibleForTesting
  DateTime? get lastTickTimeForTesting => session.lastTickTimeForTesting;

  @visibleForTesting
  Future<void> get persistFuture => session.persistFuture;

  // ----- Dispose -----

  @override
  void dispose() {
    session.dispose();
  }
}
