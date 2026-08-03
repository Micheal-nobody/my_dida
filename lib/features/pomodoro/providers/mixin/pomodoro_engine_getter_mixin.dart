import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_ticker.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_engine.dart';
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

  bool get autoStartBreak => _engine.autoStartBreak;

  bool get autoStartFocus => _engine.autoStartFocus;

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

  void skipBreak() => _engine.skipBreak();

  void selectFocus() => _engine.selectFocus();

  void selectShortBreak() => _engine.selectShortBreak();

  void selectLongBreak() => _engine.selectLongBreak();

  void setAssociatedTask(Task? task) => _engine.setAssociatedTask(task);

  Future<void> loadPomodoros() => _engine.loadPomodoros();

  Future<void> addPomodoro(String name, int focusMinutes) =>
      _engine.addPomodoro(name, focusMinutes);

  Future<void> deletePomodoro(int id) => _engine.deletePomodoro(id);

  void setActivePomodoro(Pomodoro? pomodoro) =>
      _engine.setActivePomodoro(pomodoro);

  Future<int> getPomodoroTodayMinutes(int pomodoroId) =>
      _engine.getPomodoroTodayMinutes(pomodoroId);

  Future<Map<String, dynamic>> getPomodoroTotalStats(int pomodoroId) =>
      _engine.getPomodoroTotalStats(pomodoroId);

  Future<Map<String, dynamic>> getSummaryData(DateTime date) =>
      _engine.getSummaryData(date);

  Future<List<PomodoroRecord>> getWeeklyRecords(DateTime date) =>
      _engine.getWeeklyRecords(date);

  Future<List<PomodoroRecord>> getMonthlyRecords(DateTime date) =>
      _engine.getMonthlyRecords(date);

  Future<List<PomodoroRecord>> getAllRecords() => _engine.getAllRecords();

  Future<void> deleteRecord(int id) => _engine.deleteRecord(id);

  Future<void> updateSettings({
    int? focusMin,
    int? shortMin,
    int? longMin,
    int? interval,
    bool? autoBreak,
    bool? autoFocus,
    bool? autoComp,
  }) => _engine.updateSettings(
    focusMin: focusMin,
    shortMin: shortMin,
    longMin: longMin,
    interval: interval,
    autoBreak: autoBreak,
    autoFocus: autoFocus,
    autoComp: autoComp,
  );

  set focusMinutes(int val) => updateSettings(focusMin: val);

  set shortBreakMinutes(int val) => updateSettings(shortMin: val);

  set longBreakMinutes(int val) => updateSettings(longMin: val);

  set longBreakInterval(int val) => updateSettings(interval: val);

  set autoStartBreak(bool val) => updateSettings(autoBreak: val);

  set autoStartFocus(bool val) => updateSettings(autoFocus: val);

  set autoCompletedTask(bool val) => updateSettings(autoComp: val);
}
