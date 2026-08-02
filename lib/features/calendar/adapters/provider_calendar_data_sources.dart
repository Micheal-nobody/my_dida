import 'package:flutter/foundation.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/calendar/services/calendar_data_sources.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';

class ProviderCalendarTaskSource implements CalendarTaskSource {
  const ProviderCalendarTaskSource(this.provider);

  final TaskProvider provider;

  @override
  void addListener(VoidCallback listener) =>
      provider.calendarChanges.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      provider.calendarChanges.removeListener(listener);

  @override
  Future<TaskCalendarViewData> loadCalendarTaskViewData({
    required List<DateTime> visibleDates,
    required Map<DateTime, int> rruleBatchLimit,
    int futureHorizonDays = 30,
  }) => provider.loadCalendarTaskViewData(
    visibleDates: visibleDates,
    rruleBatchLimit: rruleBatchLimit,
    futureHorizonDays: futureHorizonDays,
  );

  @override
  bool operator ==(Object other) =>
      other is ProviderCalendarTaskSource &&
      identical(other.provider, provider);

  @override
  int get hashCode => identityHashCode(provider);
}

class ProviderCalendarHabitSource implements CalendarHabitSource {
  const ProviderCalendarHabitSource(this.provider);

  final HabitProvider provider;

  @override
  void addListener(VoidCallback listener) => provider.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      provider.removeListener(listener);

  @override
  List<Habit> get habits => provider.habits;

  @override
  bool isTodayCompleted(Habit habit) => provider.isTodayCompleted(habit);

  @override
  bool operator ==(Object other) =>
      other is ProviderCalendarHabitSource &&
      identical(other.provider, provider);

  @override
  int get hashCode => identityHashCode(provider);
}
