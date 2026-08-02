import 'dart:async';

import 'package:flutter/material.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/utils/performance_monitor.dart';
import 'package:my_dida/core/utils/rrule_util.dart';
import 'package:my_dida/core/utils/task_filter.dart';
import 'package:my_dida/features/calendar/models/calendar_page_config.dart';
import 'package:my_dida/features/calendar/models/calendar_page_state.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/calendar/services/calendar_data_sources.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/tasks/models/task.dart';

class CalendarPageProvider extends ChangeNotifier {
  CalendarPageProvider() {
    _state = _buildState(isLoading: false);
    unawaited(_loadConfig());
  }

  final Isar _isar = getIt<Isar>();
  CalendarPageConfig _config = CalendarPageConfig();
  DateTime _selectedDate = DateTime.now();
  CalendarTaskSource? _taskSource;
  CalendarHabitSource? _habitSource;
  TaskCalendarViewData _taskViewData = TaskCalendarViewData();
  Map<DateTime, List<Habit>> _habitsForDates = const {};
  final Map<DateTime, int> _rruleBatchLimit = {};
  int _loadVersion = 0;

  late CalendarPageState _state;

  CalendarPageState get state => _state;

  // 兼容设置弹窗；页面展示应统一读取 state。
  CalendarPageConfig get config => _configSnapshot();

  List<DateTime> _visibleDates() {
    final range = _config.viewMode == CalendarViewMode.week ? 7 : 3;
    return List.generate(
      range,
      (index) => _selectedDate.add(Duration(days: index)),
    );
  }

  List<DateTime> _loadRangeDates() {
    if (_config.viewMode != CalendarViewMode.month) return _visibleDates();
    final first = DateTime(_selectedDate.year, _selectedDate.month);
    final last = DateTime(_selectedDate.year, _selectedDate.month + 1, 0);
    return List.generate(
      last.difference(first).inDays + 1,
      (index) => first.add(Duration(days: index)),
    );
  }

  CalendarPageConfig _configSnapshot() => CalendarPageConfig(
    showCompletedTasks: _config.showCompletedTasks,
    visibleMode: _config.visibleMode,
    visibleChecklistIds: List.unmodifiable(_config.visibleChecklistIds),
    viewMode: _config.viewMode,
  );

  CalendarPagePreferences _preferencesSnapshot() => CalendarPagePreferences(
    showCompletedTasks: _config.showCompletedTasks,
    visibleMode: _config.visibleMode,
    visibleChecklistIds: _config.visibleChecklistIds,
    viewMode: _config.viewMode,
  );

  List<Task> _filterTasks(Iterable<Task> tasks) => tasks
      .toList()
      .filterByIsDone(!_config.showCompletedTasks)
      .filterByChecklistIds(
        isCustomMode: _config.visibleMode == CalendarVisibleMode.custom,
        visibleChecklistIds: _config.visibleChecklistIds,
      );

  CalendarPageState _buildState({bool? isLoading, Object? error}) {
    final days = <DateTime, CalendarDayData>{};
    for (final date in _loadRangeDates()) {
      final normalized = DateTime(date.year, date.month, date.day);
      final taskDay = _taskViewData.days[normalized] ?? CalendarTaskDayData();
      final habits = _habitsForDates[normalized] ?? const <Habit>[];
      days[normalized] = CalendarDayData(
        timedTasks: _filterTasks(taskDay.timedTasks),
        allDayTasks: _filterTasks(taskDay.allDayTasks),
        timedHabits: habits.where(
          (habit) => habit.remindTime.hour != 0 || habit.remindTime.minute != 0,
        ),
        allDayHabits: habits.where(
          (habit) => habit.remindTime.hour == 0 && habit.remindTime.minute == 0,
        ),
        rruleHasMore: taskDay.rruleHasMore,
      );
    }

    final filteredCrossDay = _taskViewData.crossDayLayout
        .where((item) => _filterTasks([item.task]).isNotEmpty)
        .toList();
    final visibleCrossDay = _compactCrossDayLayout(filteredCrossDay);
    return CalendarPageState(
      config: _preferencesSnapshot(),
      selectedDate: _selectedDate,
      visibleDates: _visibleDates(),
      days: days,
      crossDayLayout: visibleCrossDay,
      crossDayLaneCount: visibleCrossDay.fold(
        0,
        (count, item) => count > item.lane + 1 ? count : item.lane + 1,
      ),
      isLoading: isLoading ?? _state.isLoading,
      error: error,
    );
  }

  List<CalendarCrossDayTaskLayout> _compactCrossDayLayout(
    List<CalendarCrossDayTaskLayout> items,
  ) {
    final laneEndColumns = <int>[];
    return items.map((item) {
      var lane = laneEndColumns.indexWhere(
        (lastEnd) => lastEnd < item.startColumn,
      );
      if (lane < 0) {
        lane = laneEndColumns.length;
        laneEndColumns.add(item.endColumn);
      } else {
        laneEndColumns[lane] = item.endColumn;
      }
      return CalendarCrossDayTaskLayout(
        task: item.task,
        startColumn: item.startColumn,
        endColumn: item.endColumn,
        lane: lane,
      );
    }).toList();
  }

  void _publish({bool? isLoading, Object? error}) {
    _state = _buildState(isLoading: isLoading, error: error);
    notifyListeners();
  }

  Future<void> _loadConfig() async {
    final existing = await _isar.calendarPageConfigs.where().findFirst();
    if (existing != null) {
      _config = existing;
    } else {
      await _isar.writeTxn(() => _isar.calendarPageConfigs.put(_config));
    }
    _publish();
    await _loadCalendarData();
  }

  void updateDependencies(
    CalendarTaskSource taskSource,
    CalendarHabitSource habitSource,
  ) {
    final taskChanged = _taskSource != taskSource;
    final habitChanged = _habitSource != habitSource;
    if (!taskChanged && !habitChanged) return;
    if (taskChanged) _taskSource?.removeListener(_onDependencyChanged);
    if (habitChanged) _habitSource?.removeListener(_onDependencyChanged);
    _taskSource = taskSource;
    _habitSource = habitSource;
    if (taskChanged) {
      _taskSource!.addListener(_onDependencyChanged);
    }
    if (habitChanged) {
      _habitSource!.addListener(_onDependencyChanged);
    }
    unawaited(_loadCalendarData());
  }

  @override
  void dispose() {
    _taskSource?.removeListener(_onDependencyChanged);
    _habitSource?.removeListener(_onDependencyChanged);
    super.dispose();
  }

  void _onDependencyChanged() => unawaited(_loadCalendarData());

  Future<void> updateConfig({
    bool? showCompletedTasks,
    CalendarVisibleMode? visibleMode,
    List<int>? visibleChecklistIds,
    CalendarViewMode? viewMode,
  }) async {
    if (showCompletedTasks != null) {
      _config.showCompletedTasks = showCompletedTasks;
    }
    if (visibleMode != null) _config.visibleMode = visibleMode;
    if (visibleChecklistIds != null) {
      _config.visibleChecklistIds = List.of(visibleChecklistIds);
    }
    if (viewMode != null) _config.viewMode = viewMode;
    _publish();
    await _isar.writeTxn(() => _isar.calendarPageConfigs.put(_config));
    await _loadCalendarData();
  }

  void setSelectedDate(DateTime date) {
    _selectedDate = date;
    _publish(isLoading: true);
    unawaited(_loadCalendarData());
  }

  void loadCalendarData() => unawaited(_loadCalendarData());

  void loadMoreRRuleForDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    _rruleBatchLimit[normalized] = (_rruleBatchLimit[normalized] ?? 5) + 5;
    unawaited(_loadCalendarData());
  }

  Future<void> _loadCalendarData() async {
    final currentVersion = ++_loadVersion;
    if (_taskSource == null || _habitSource == null) return;
    _publish(isLoading: true);
    try {
      await PerformanceMonitor.timeAsyncOperation(
        OperationName.calendar_load_tasks,
        () async {
          final rangeDates = _loadRangeDates();
          if (rangeDates.isEmpty) return;
          final taskViewData = await PerformanceMonitor.timeAsyncOperation(
            OperationName.load_calendar_task_view,
            () => _taskSource!.loadCalendarTaskViewData(
              visibleDates: rangeDates,
              rruleBatchLimit: _rruleBatchLimit,
            ),
          );
          if (currentVersion != _loadVersion) return;
          final habitsMap = _projectHabits(rangeDates, _habitSource!.habits);
          if (currentVersion != _loadVersion) return;
          _taskViewData = taskViewData;
          _habitsForDates = habitsMap;
          for (final date in rangeDates) {
            final normalized = DateTime(date.year, date.month, date.day);
            _rruleBatchLimit.putIfAbsent(normalized, () => 5);
          }
          _publish(isLoading: false);
        },
      );
    } on Object catch (error) {
      if (currentVersion == _loadVersion) {
        _publish(isLoading: false, error: error);
      }
    }
  }

  Map<DateTime, List<Habit>> _projectHabits(
    List<DateTime> rangeDates,
    List<Habit> habits,
  ) {
    final result = <DateTime, List<Habit>>{};
    for (final date in rangeDates) {
      final normalized = DateTime(date.year, date.month, date.day);
      result[normalized] = habits.where((habit) {
        if (_habitSource!.isTodayCompleted(habit)) return false;
        if (habit.rrule.isNone) return true;
        final start = DateTime(
          habit.startDate.year,
          habit.startDate.month,
          habit.startDate.day,
          habit.remindTime.hour,
          habit.remindTime.minute,
        );
        return RRuleUtil.getOccurrencesInRange(
          start,
          habit.rrule.toRRuleString() ?? '',
          normalized,
          normalized.add(const Duration(days: 1)),
        ).isNotEmpty;
      }).toList();
    }
    return result;
  }
}
