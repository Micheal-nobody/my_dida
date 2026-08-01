import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tomato/models/custom_tomato.dart';
import 'package:my_dida/features/tomato/models/tomato_record.dart';
import 'package:my_dida/features/tomato/models/tomato_ticker.dart';

abstract interface class TomatoSessionController {
  Future<void>? get initialization;

  Stream<void> get stateChanges;

  int get duration;

  int get totalDuration;

  TomatoStatus get status;

  bool get isRunning;

  bool get isPaused;

  int get completedTomatoCount;

  DateTime? get startTime;

  Task? get associatedTask;

  CustomTomato? get activeCustomTomato;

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

  void dispose();
}

abstract interface class TomatoSettings {
  int get focusMinutes;

  int get shortBreakMinutes;

  int get longBreakMinutes;

  int get longBreakInterval;

  bool get autoStartBreak;

  bool get autoStartFocus;

  bool get autoCompletedTask;

  bool get isWakelockEnabled;

  int get immersivePageIndex;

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
}

abstract interface class TomatoHistoryQuery {
  List<CustomTomato> get customTomatoes;

  Future<void> loadCustomTomatoes();

  Future<void> addCustomTomato(String name, int focusMinutes);

  Future<void> deleteCustomTomato(int id);

  Future<int> getCustomTomatoTodayMinutes(int customTomatoId);

  Future<Map<String, dynamic>> getCustomTomatoTotalStats(int customTomatoId);

  Future<Map<String, dynamic>> getSummaryData(DateTime date);

  Future<List<TomatoRecord>> getWeeklyRecords(DateTime date);

  Future<List<TomatoRecord>> getMonthlyRecords(DateTime date);

  Future<List<TomatoRecord>> getAllRecords();

  Future<void> deleteRecord(int id);
}
