import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/habits/models/check_in_policy.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/models/habit_check_in_record.dart';
import 'package:my_dida/features/habits/services/habit_week_completion_calculator.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';

void main() {
  Habit habit({
    required int id,
    required CheckInContext policy,
    RepeatPattern repeat = const RepeatPattern.daily(),
  }) =>
      Habit(
          name: '习惯$id',
          icon: '',
          remindTime: DateTime(2026, 8, 17, 9),
          startDate: DateTime(2026, 8, 17),
          totalCheckInCount: 0,
          longestContinuousCheckInDays: 0,
          rrule: repeat,
        )
        ..id = id
        ..checkInContext = policy;

  HabitCheckInRecord record(
    int habitId,
    DateTime day, {
    int value = 1,
    bool skipped = false,
  }) => HabitCheckInRecord(
    habitId: habitId,
    checkInTime: day,
    checkInValue: value.toDouble(),
    isSkip: skipped,
  );

  test('按日期、目标和重复规则计算每日达成率', () {
    final monday = DateTime(2026, 8, 17);
    final habits = [
      habit(id: 1, policy: YesNoCheckInContext()),
      habit(id: 2, policy: CountCheckInContext(targetValue: 3, unit: '次')),
      habit(
        id: 3,
        policy: YesNoCheckInContext(),
        repeat: const RepeatPattern.weekly([DateTime.tuesday]),
      ),
    ];
    final records = [
      record(1, monday),
      record(2, monday, value: 1),
      record(2, monday.add(const Duration(hours: 1)), value: 2),
      record(3, monday),
      record(1, monday.add(const Duration(days: 1)), skipped: true),
    ];

    final rates = HabitWeekCompletionCalculator.calculate(
      weekStart: monday,
      now: monday.add(const Duration(days: 1, hours: 12)),
      habits: habits,
      records: records,
    );

    expect(rates, [1, 0, 0, 0, 0, 0, 0]);
  });

  test('Count 未达标、无应执行习惯和未来日期均为零', () {
    final monday = DateTime(2026, 8, 17);
    final count = habit(
      id: 1,
      policy: CountCheckInContext(targetValue: 3, unit: '次'),
      repeat: const RepeatPattern.weekly([DateTime.monday]),
    );

    final rates = HabitWeekCompletionCalculator.calculate(
      weekStart: monday,
      now: monday,
      habits: [count],
      records: [record(1, monday, value: 2)],
    );

    expect(rates, [0, 0, 0, 0, 0, 0, 0]);
  });
}
