import 'dart:collection';

import 'package:my_dida/features/calendar/models/calendar_page_config.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/tasks/models/task.dart';

class CalendarDayData {
  CalendarDayData({
    Iterable<Task> timedTasks = const [],
    Iterable<Task> allDayTasks = const [],
    Iterable<Habit> timedHabits = const [],
    Iterable<Habit> allDayHabits = const [],
    this.rruleHasMore = false,
  }) : timedTasks = List.unmodifiable(timedTasks),
       allDayTasks = List.unmodifiable(allDayTasks),
       timedHabits = List.unmodifiable(timedHabits),
       allDayHabits = List.unmodifiable(allDayHabits);

  final List<Task> timedTasks;
  final List<Task> allDayTasks;
  final List<Habit> timedHabits;
  final List<Habit> allDayHabits;
  final bool rruleHasMore;

  List<Task> get allTasks => List.unmodifiable([...allDayTasks, ...timedTasks]);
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
