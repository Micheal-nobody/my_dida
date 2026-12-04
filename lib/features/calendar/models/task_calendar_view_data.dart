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

class TaskCalendarViewData {
  TaskCalendarViewData({Map<DateTime, CalendarTaskDayData> days = const {}})
    : days = UnmodifiableMapView(days);

  final Map<DateTime, CalendarTaskDayData> days;
}
