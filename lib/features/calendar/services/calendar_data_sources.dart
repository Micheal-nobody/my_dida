import 'package:flutter/foundation.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/habits/models/habit.dart';

abstract interface class CalendarTaskSource implements Listenable {
  Future<TaskCalendarViewData> loadCalendarTaskViewData({
    required List<DateTime> visibleDates,
    required Map<DateTime, int> rruleBatchLimit,
    int futureHorizonDays = 30,
  });
}

abstract interface class CalendarHabitSource implements Listenable {
  List<Habit> get habits;

  bool isTodayCompleted(Habit habit);
}
