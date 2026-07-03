import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/events/event_bus.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';
import 'package:my_dida/features/tomato/models/custom_tomato.dart';
import 'package:my_dida/features/tomato/models/tomato_record.dart';
import 'package:my_dida/features/tomato/models/tomato_ticker.dart';
import 'package:my_dida/features/tomato/repositories/custom_tomato_repository.dart';
import 'package:my_dida/features/tomato/repositories/tomato_record_repository.dart';
import 'package:my_dida/features/tomato/services/tomato_engine.dart';

export 'package:my_dida/features/tomato/models/tomato_ticker.dart'
    show
        TomatoStatus,
        TomatoEvent,
        TomatoTickEvent,
        TomatoFocusCompleteEvent,
        TomatoBreakCompleteEvent,
        TomatoAbandonEvent,
        TomatoStatusChangedEvent;

class TomatoProvider with ChangeNotifier {
  TomatoProvider({
    TomatoRecordRepository? tomatoRecordRepository,
    CustomTomatoRepository? customTomatoRepository,
    EventBus? eventBus,
    NotificationService? notificationService,
    ChecklistRepository? checklistRepository,
    TomatoTicker? ticker,
    Isar? isar,
    TomatoEngine? engine,
  })  : _isPrivateEngine = (engine == null &&
            (tomatoRecordRepository != null ||
                customTomatoRepository != null ||
                eventBus != null ||
                notificationService != null ||
                checklistRepository != null ||
                ticker != null ||
                isar != null)),
        _engine = engine ??
            ((tomatoRecordRepository != null ||
                    customTomatoRepository != null ||
                    eventBus != null ||
                    notificationService != null ||
                    checklistRepository != null ||
                    ticker != null ||
                    isar != null)
                ? TomatoEngineImpl(
                    tomatoRecordRepository: tomatoRecordRepository,
                    customTomatoRepository: customTomatoRepository,
                    eventBus: eventBus,
                    notificationService: notificationService,
                    checklistRepository: checklistRepository,
                    ticker: ticker,
                    isar: isar,
                  )
                : getIt<TomatoEngine>()) {
    _subscription = _engine.stateChanges.listen((_) {
      notifyListeners();
    });
  }

  final TomatoEngine _engine;
  final bool _isPrivateEngine;
  late final StreamSubscription<void> _subscription;
  bool _isDisposed = false;

  Future<void>? get initialization => _engine.initialization;

  int get duration => _engine.duration;
  int get totalDuration => _engine.totalDuration;
  TomatoStatus get status => _engine.status;
  bool get isRunning => _engine.isRunning;
  bool get isPaused => _engine.isPaused;
  int get completedTomatoCount => _engine.completedTomatoCount;
  DateTime? get startTime => _engine.startTime;
  Task? get associatedTask => _engine.associatedTask;
  CustomTomato? get activeCustomTomato => _engine.activeCustomTomato;
  List<CustomTomato> get customTomatoes => _engine.customTomatoes;

  bool countUpMode = false;

  void toggleCountUpMode() {
    countUpMode = !countUpMode;
    notifyListeners();
  }

  bool get isWakelockEnabled => _engine.isWakelockEnabled;
  int get immersivePageIndex => _engine.immersivePageIndex;

  Future<void> updateWakelockEnabled(bool enabled) async {
    await _engine.updateWakelockEnabled(enabled);
  }

  Future<void> updateImmersivePageIndex(int index) async {
    await _engine.updateImmersivePageIndex(index);
  }

  int get focusMinutes => _engine.focusMinutes;
  int get shortBreakMinutes => _engine.shortBreakMinutes;
  int get longBreakMinutes => _engine.longBreakMinutes;
  int get longBreakInterval => _engine.longBreakInterval;
  bool get autoStartBreak => _engine.autoStartBreak;
  bool get autoStartFocus => _engine.autoStartFocus;
  bool get autoCompletedTask => _engine.autoCompletedTask;

  set focusMinutes(int val) => updateSettings(focusMin: val);
  set shortBreakMinutes(int val) => updateSettings(shortMin: val);
  set longBreakMinutes(int val) => updateSettings(longMin: val);
  set longBreakInterval(int val) => updateSettings(interval: val);
  set autoStartBreak(bool val) => updateSettings(autoBreak: val);
  set autoStartFocus(bool val) => updateSettings(autoFocus: val);
  set autoCompletedTask(bool val) => updateSettings(autoComp: val);

  String get statusText {
    switch (status) {
      case TomatoStatus.focus:
        return '专注中';
      case TomatoStatus.shortBreak:
        return '短休中';
      case TomatoStatus.longBreak:
        return '长休中';
      case TomatoStatus.idle:
        return '准备专注';
    }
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
  Future<void> loadCustomTomatoes() => _engine.loadCustomTomatoes();
  Future<void> addCustomTomato(String name, int focusMinutes) =>
      _engine.addCustomTomato(name, focusMinutes);
  Future<void> deleteCustomTomato(int id) => _engine.deleteCustomTomato(id);
  void setActiveCustomTomato(CustomTomato? tomato) =>
      _engine.setActiveCustomTomato(tomato);
  Future<int> getCustomTomatoTodayMinutes(int customTomatoId) =>
      _engine.getCustomTomatoTodayMinutes(customTomatoId);
  Future<Map<String, dynamic>> getCustomTomatoTotalStats(int customTomatoId) =>
      _engine.getCustomTomatoTotalStats(customTomatoId);

  Future<void> updateSettings({
    int? focusMin,
    int? shortMin,
    int? longMin,
    int? interval,
    bool? autoBreak,
    bool? autoFocus,
    bool? autoComp,
  }) =>
      _engine.updateSettings(
        focusMin: focusMin,
        shortMin: shortMin,
        longMin: longMin,
        interval: interval,
        autoBreak: autoBreak,
        autoFocus: autoFocus,
        autoComp: autoComp,
      );

  Future<Map<String, dynamic>> getSummaryData(DateTime date) =>
      _engine.getSummaryData(date);
  Future<List<TomatoRecord>> getWeeklyRecords(DateTime date) =>
      _engine.getWeeklyRecords(date);
  Future<List<TomatoRecord>> getMonthlyRecords(DateTime date) =>
      _engine.getMonthlyRecords(date);
  Future<List<TomatoRecord>> getAllRecords() => _engine.getAllRecords();
  Future<void> deleteRecord(int id) => _engine.deleteRecord(id);

  @override
  void notifyListeners() {
    if (!_isDisposed) {
      super.notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription.cancel();
    if (_isPrivateEngine) {
      _engine.dispose();
    }
    super.dispose();
  }
}
