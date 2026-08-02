import 'dart:collection';

import 'package:my_dida/features/tasks/models/task.dart';

class CalendarTaskDayData {
  CalendarTaskDayData({
    Iterable<Task> timedTasks = const [],
    Iterable<Task> allDayTasks = const [],
    this.rruleHasMore = false,
  }) : timedTasks = List.unmodifiable(timedTasks),
       allDayTasks = List.unmodifiable(allDayTasks);

  final List<Task> timedTasks;
  final List<Task> allDayTasks;
  final bool rruleHasMore;

  List<Task> get allTasks => List.unmodifiable([...allDayTasks, ...timedTasks]);
}

class CalendarCrossDayTaskLayout {
  const CalendarCrossDayTaskLayout({
    required this.task,
    required this.startColumn,
    required this.endColumn,
    required this.lane,
  });

  final Task task;
  final int startColumn;
  final int endColumn;
  final int lane;
}

class TaskCalendarViewData {
  TaskCalendarViewData({
    Map<DateTime, CalendarTaskDayData> days = const {},
    Iterable<CalendarCrossDayTaskLayout> crossDayLayout = const [],
    this.crossDayLaneCount = 0,
  }) : days = UnmodifiableMapView(days),
       crossDayLayout = List.unmodifiable(crossDayLayout);

  final Map<DateTime, CalendarTaskDayData> days;
  final List<CalendarCrossDayTaskLayout> crossDayLayout;
  final int crossDayLaneCount;
}
