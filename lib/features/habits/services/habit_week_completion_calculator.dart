import 'package:my_dida/features/habits/models/check_in_policy.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/models/habit_check_in_record.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';

class HabitWeekCompletionCalculator {
  const HabitWeekCompletionCalculator._();

  static List<double> calculate({
    required DateTime weekStart,
    required DateTime now,
    required List<Habit> habits,
    required List<HabitCheckInRecord> records,
  }) {
    final normalizedStart = _dateOnly(weekStart);
    final today = _dateOnly(now);
    return List.generate(7, (index) {
      final date = normalizedStart.add(Duration(days: index));
      if (date.isAfter(today)) return 0;

      final scheduled = habits
          .where((habit) => !habit.isArchived && _isScheduled(habit, date))
          .toList();
      if (scheduled.isEmpty) return 0;

      var completed = 0;
      for (final habit in scheduled) {
        final dayRecords = records.where(
          (record) =>
              record.habitId == habit.id &&
              !record.isSkip &&
              _isSameDate(record.checkInTime, date),
        );
        final context = habit.checkInContext;
        if (context is YesNoCheckInContext) {
          if (dayRecords.isNotEmpty) completed++;
        } else if (context is CountCheckInContext) {
          final total = dayRecords.fold<double>(
            0,
            (sum, record) => sum + record.checkInValue,
          );
          if (total >= context.targetValue) completed++;
        }
      }
      return completed / scheduled.length;
    });
  }

  static bool _isScheduled(Habit habit, DateTime date) {
    final start = _dateOnly(habit.startDate);
    if (date.isBefore(start)) return false;

    final pattern = habit.rrule;
    final elapsedDays = date.difference(start).inDays;
    switch (pattern.type) {
      case RepeatType.none:
        return true;
      case RepeatType.daily:
        return elapsedDays % pattern.interval == 0;
      case RepeatType.weekly:
        final weekdays = pattern.weekdays.isEmpty
            ? [start.weekday]
            : pattern.weekdays;
        final startWeek = start.subtract(Duration(days: start.weekday - 1));
        final dateWeek = date.subtract(Duration(days: date.weekday - 1));
        final elapsedWeeks = dateWeek.difference(startWeek).inDays ~/ 7;
        return elapsedWeeks % pattern.interval == 0 &&
            weekdays.contains(date.weekday);
      case RepeatType.monthly:
        final elapsedMonths =
            (date.year - start.year) * 12 + date.month - start.month;
        return elapsedMonths % pattern.interval == 0 &&
            date.day == (pattern.dayOfMonth ?? start.day);
      case RepeatType.yearly:
        return (date.year - start.year) % pattern.interval == 0 &&
            date.month == (pattern.month ?? start.month) &&
            date.day == (pattern.dayOfMonth ?? start.day);
      case RepeatType.ebbinghaus:
        return const [1, 2, 4, 7, 15, 30].contains(elapsedDays);
      case RepeatType.workday:
        return date.weekday >= DateTime.monday &&
            date.weekday <= DateTime.friday;
    }
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static bool _isSameDate(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;
}
