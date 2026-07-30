import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';

void main() {
  final domain = TaskScheduleDomain();

  test('固定时间的日历型重复保持开始与结束的当地钟表时间', () {
    final schedule = TaskSchedule(
      time: TaskTime(
        startTime: DateTime.utc(2026, 3, 7, 14),
        endTime: DateTime.utc(2026, 3, 7, 15),
        timezone: 'America/New_York',
      ),
      repeat: const RepeatPattern.daily(1),
    );

    final occurrence = domain.projectOccurrence(
      schedule,
      DateTime.utc(2026, 3, 9),
    );

    expect(occurrence.startTime, DateTime.utc(2026, 3, 9, 13));
    expect(occurrence.endTime, DateTime.utc(2026, 3, 9, 14));
  });

  test('固定时间范围的跨日与重叠按当地日期判断', () {
    final schedule = TaskSchedule(
      time: TaskTime(
        startTime: DateTime.utc(2026, 3, 8, 4, 30),
        endTime: DateTime.utc(2026, 3, 8, 7, 30),
        timezone: 'America/New_York',
      ),
    );

    expect(domain.isCrossDay(schedule), isTrue);
    expect(
      domain.overlapsDateRange(
        schedule,
        DateTime(2026, 3, 7),
        DateTime(2026, 3, 7),
      ),
      isTrue,
    );
    expect(
      domain.overlapsDateRange(
        schedule,
        DateTime(2026, 3, 9),
        DateTime(2026, 3, 9),
      ),
      isFalse,
    );
  });
}
