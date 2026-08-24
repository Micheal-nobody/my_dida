import 'dart:collection';

import 'package:my_dida/features/calendar/models/calendar_page_config.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/tasks/models/task.dart';

class CalendarDayData {
  CalendarDayData({
    CalendarTaskDayData? taskData,
    Iterable<Habit> timedHabits = const [],
    Iterable<Habit> allDayHabits = const [],
  }) : taskData = taskData ?? CalendarTaskDayData(),
       timedHabits = List.unmodifiable(timedHabits),
       allDayHabits = List.unmodifiable(allDayHabits);

  final CalendarTaskDayData taskData;
  final List<Habit> timedHabits;
  final List<Habit> allDayHabits;

  List<Task> get timedTasks => taskData.timedTasks;

  List<Task> get allDayTasks => taskData.allDayTasks;

  bool get rruleHasMore => taskData.rruleHasMore;

  List<Task> get allTasks => taskData.allTasks;
}

class CalendarPagePreferences {
  CalendarPagePreferences({
    required this.showCompletedTasks,
    required this.visibleMode,
    required Iterable<int> visibleChecklistIds,
    required this.viewMode,
  }) : visibleChecklistIds = List.unmodifiable(visibleChecklistIds);

  final bool showCompletedTasks;
  final CalendarVisibleMode visibleMode;
  final List<int> visibleChecklistIds;
  final CalendarViewMode viewMode;
}

class CalendarPageState {
  CalendarPageState({
    required this.config,
    required this.selectedDate,
    required Iterable<DateTime> visibleDates,
    Map<DateTime, CalendarDayData> days = const {},
    Iterable<CalendarCrossDayTaskLayout> crossDayLayout = const [],
    this.crossDayLaneCount = 0,
    this.isLoading = false,
    this.error,
  }) : visibleDates = List.unmodifiable(visibleDates),
       days = UnmodifiableMapView(days),
       crossDayLayout = List.unmodifiable(crossDayLayout);

  final CalendarPagePreferences config;
  final DateTime selectedDate;
  final List<DateTime> visibleDates;
  final Map<DateTime, CalendarDayData> days;
  final List<CalendarCrossDayTaskLayout> crossDayLayout;
  final int crossDayLaneCount;
  final bool isLoading;
  final Object? error;

  CalendarDayData day(DateTime date) =>
      days[DateTime(date.year, date.month, date.day)] ?? CalendarDayData();
}
