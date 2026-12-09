import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_ticker.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_engine.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_record_stats.dart';
import 'package:my_dida/features/tasks/models/task.dart';

abstract class EngineManager {
  EngineManager(PomodoroEngine engine) : _engine = engine;

  final PomodoroEngine _engine;

  Future<void>? get initialization => _engine.initialization;

  int get duration => _engine.duration;

  int get totalDuration => _engine.totalDuration;

  PomodoroStatus get status => _engine.status;

  bool get isRunning => _engine.isRunning;

  bool get isPaused => _engine.isPaused;

  bool get awaitingNextPhase => _engine.awaitingNextPhase;

  int get completedPomodoroCount => _engine.completedPomodoroCount;

  DateTime? get startTime => _engine.startTime;

  Task? get associatedTask => _engine.associatedTask;

  Pomodoro? get activePomodoro => _engine.activePomodoro;

  List<Pomodoro> get customPomodoros => _engine.customPomodoros;

  bool get isWakelockEnabled => _engine.isWakelockEnabled;

  int get immersivePageIndex => _engine.immersivePageIndex;

  int get focusMinutes => _engine.focusMinutes;

  int get shortBreakMinutes => _engine.shortBreakMinutes;

  int get longBreakMinutes => _engine.longBreakMinutes;

  int get longBreakInterval => _engine.longBreakInterval;

  bool get autoCompletedTask => _engine.autoCompletedTask;

  Future<void> updateWakelockEnabled(bool enabled) async {
    await _engine.updateWakelockEnabled(enabled);
  }

  Future<void> updateImmersivePageIndex(int index) async {
    await _engine.updateImmersivePageIndex(index);
  }

  void start() => _engine.start();

  void pause() => _engine.pause();

  void resume() => _engine.resume();

  Future<void> abandon() => _engine.abandon();

  void finishFocusEarly() => _engine.finishFocusEarly();

  void skipBreak() => _engine.skipBreak();

  void selectFocus() => _engine.selectFocus();

  void selectShortBreak() => _engine.selectShortBreak();

  void selectLongBreak() => _engine.selectLongBreak();

  void setAssociatedTask(Task? task) => _engine.setAssociatedTask(task);

  Future<void> loadPomodoros() => _engine.loadPomodoros();

  Future<void> addPomodoro(String name, int focusMinutes) =>
      _engine.addPomodoro(name, focusMinutes);

  Future<void> deletePomodoro(int id) => _engine.deletePomodoro(id);

  Future<void> updatePomodoro(
    int id, {
    String? name,
    int? focusMinutes,
  }) => _engine.updatePomodoro(id, name: name, focusMinutes: focusMinutes);

  void setActivePomodoro(Pomodoro? pomodoro) =>
      _engine.setActivePomodoro(pomodoro);

  Future<int> getPomodoroTodayMinutes(int pomodoroId) =>
      _engine.getPomodoroTodayMinutes(pomodoroId);

  Future<PomodoroPresetStats> getPomodoroPresetStats(int pomodoroId) =>
      _engine.getPomodoroPresetStats(pomodoroId);

  Future<List<PomodoroRecord>> getCompletedPomodoroRecords(int pomodoroId) =>
      _engine.getCompletedPomodoroRecords(pomodoroId);

  Future<void> addRecord(PomodoroRecord record) => _engine.addRecord(record);

  Future<PomodoroPeriodSummary> getDaySummary(DateTime date) =>
      _engine.getDaySummary(date);

  Future<PomodoroPeriodSummary> getWeekSummary(DateTime date) =>
      _engine.getWeekSummary(date);

  Future<PomodoroPeriodSummary> getMonthSummary(DateTime date) =>
      _engine.getMonthSummary(date);

  Future<PomodoroPeriodSummary> getAllSummary() => _engine.getAllSummary();

  Future<void> deleteRecord(int id) => _engine.deleteRecord(id);

  Future<void> updateSettings({
    int? focusMin,
    int? shortMin,
    int? longMin,
    int? interval,
    bool? autoComp,
  }) => _engine.updateSettings(
    focusMin: focusMin,
    shortMin: shortMin,
    longMin: longMin,
    interval: interval,
    autoComp: autoComp,
  );

  set focusMinutes(int val) => updateSettings(focusMin: val);

  set shortBreakMinutes(int val) => updateSettings(shortMin: val);

  set longBreakMinutes(int val) => updateSettings(longMin: val);

  set longBreakInterval(int val) => updateSettings(interval: val);

  set autoCompletedTask(bool val) => updateSettings(autoComp: val);
}
