import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_ticker.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_record_stats.dart';
import 'package:my_dida/features/tasks/models/task.dart';

abstract interface class PomodoroSessionController {
  Future<void>? get initialization;

  Stream<void> get stateChanges;

  int get duration;

  int get totalDuration;

  PomodoroStatus get status;

  bool get isRunning;

  bool get isPaused;

  bool get awaitingNextPhase;

  int get completedPomodoroCount;

  DateTime? get startTime;

  Task? get associatedTask;

  Pomodoro? get activePomodoro;

  void start();

  void pause();

  void resume();

  Future<void> abandon();

  void finishFocusEarly();

  void skipBreak();

  void selectFocus();

  void selectShortBreak();

  void selectLongBreak();

  void setAssociatedTask(Task? task);

  void setActivePomodoro(Pomodoro? pomodoro);

  void dispose();
}

abstract interface class PomodoroSettings {
  int get focusMinutes;

  int get shortBreakMinutes;

  int get longBreakMinutes;

  int get longBreakInterval;

  bool get autoCompletedTask;

  bool get isWakelockEnabled;

  int get immersivePageIndex;

  Future<void> updateSettings({
    int? focusMin,
    int? shortMin,
    int? longMin,
    int? interval,
    bool? autoComp,
  });

  Future<void> updateWakelockEnabled(bool enabled);

  Future<void> updateImmersivePageIndex(int index);
}

abstract interface class PomodoroHistoryQuery {
  List<Pomodoro> get customPomodoros;

  Future<void> loadPomodoros();

  Future<void> addPomodoro(String name, int focusMinutes);

  Future<void> deletePomodoro(int id);

  Future<void> updatePomodoro(int id, {String? name, int? focusMinutes});

  Future<int> getPomodoroTodayMinutes(int customTomatoId);

  Future<PomodoroPresetStats> getPomodoroPresetStats(int pomodoroId);

  Future<List<PomodoroRecord>> getCompletedPomodoroRecords(int pomodoroId);

  Future<void> addRecord(PomodoroRecord record);

  Future<PomodoroPeriodSummary> getDaySummary(DateTime date);

  Future<PomodoroPeriodSummary> getWeekSummary(DateTime date);

  Future<PomodoroPeriodSummary> getMonthSummary(DateTime date);

  Future<PomodoroPeriodSummary> getAllSummary();

  Future<void> deleteRecord(int id);
}
