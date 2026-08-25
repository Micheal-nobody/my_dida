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

  test('日历拖拽固定任务按任务时区解释墙上时间', () {
    final source = TaskTime(
      startTime: DateTime.utc(2026, 7, 30),
      timezone: 'Asia/Tokyo',
    );

    final moved = domain.moveToWallTime(source, DateTime(2026, 8, 1, 9));

    expect(moved.startTime, DateTime.utc(2026, 8, 1));
    expect(moved.timezone, 'Asia/Tokyo');
    expect(
      domain.wallAnchor(TaskSchedule(time: moved)),
      DateTime.utc(2026, 8, 1, 9),
    );
  });

  test('日历拖拽浮动任务保留墙上时间', () {
    final source = TaskTime(
      startTime: DateTime.utc(2026, 7, 30, 9),
      timezone: 'America/New_York',
      isFloating: true,
    );

    final moved = domain.moveToWallTime(source, DateTime(2026, 8, 1, 9));

    expect(moved.startTime, DateTime.utc(2026, 8, 1, 9));
    expect(moved.isFloating, isTrue);
  });

  test('日历拖拽固定时间段保持真实持续时长', () {
    final source = TaskTime(
      startTime: DateTime.utc(2026, 3, 7, 6, 30),
      endTime: DateTime.utc(2026, 3, 7, 8),
      timezone: 'America/New_York',
    );

    final moved = domain.moveToWallTime(source, DateTime(2026, 3, 8, 3, 30));

    expect(moved.startTime, DateTime.utc(2026, 3, 8, 7, 30));
    expect(
      moved.endTime!.difference(moved.startTime!),
      const Duration(minutes: 90),
    );
  });

  test('日历拖拽自动跨过 DST 缺口并在重复时刻选择第一次', () {
    final source = TaskTime(
      startTime: DateTime.utc(2026, 3, 7, 7),
      timezone: 'America/New_York',
    );

    final gap = domain.moveToWallTime(source, DateTime(2026, 3, 8, 2, 30));
    final repeated = domain.moveToWallTime(
      source,
      DateTime(2026, 11, 1, 1, 30),
    );

    expect(gap.startTime, DateTime.utc(2026, 3, 8, 7, 30));
    expect(repeated.startTime, DateTime.utc(2026, 11, 1, 5, 30));
  });
}
