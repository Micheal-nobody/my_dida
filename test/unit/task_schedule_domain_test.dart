import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';

void main() {
  final domain = TaskScheduleDomain();

  test('重复任务在发生日期沿用本地墙上时分与持续时长', () {
    final schedule = TaskSchedule(
      time: TaskTime(
        startTime: DateTime(2026, 3, 7, 14),
        endTime: DateTime(2026, 3, 7, 15, 30),
      ),
      repeat: const RepeatPattern.daily(1),
    );

    final occurrence = domain.projectOccurrence(schedule, DateTime(2026, 3, 9));

    expect(occurrence.startTime, DateTime.utc(2026, 3, 9, 14));
    expect(occurrence.endTime, DateTime.utc(2026, 3, 9, 15, 30));
    expect(
      occurrence.endTime!.difference(occurrence.startTime!),
      const Duration(minutes: 90),
    );
  });

  test('重复时间点任务沿用本地墙上时分且不含结束时间', () {
    final schedule = TaskSchedule(
      time: TaskTime(startTime: DateTime(2026, 3, 7, 23, 15)),
      repeat: const RepeatPattern.weekly([1]),
    );

    final occurrence = domain.projectOccurrence(schedule, DateTime(2026, 3, 9));

    expect(occurrence.startTime, DateTime.utc(2026, 3, 9, 23, 15));
    expect(occurrence.endTime, isNull);
  });

  test('跨日本地时间范围按开始与结束的本地日期判断', () {
    final schedule = TaskSchedule(
      time: TaskTime(
        startTime: DateTime(2026, 3, 7, 23),
        endTime: DateTime(2026, 3, 8, 2),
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
        DateTime(2026, 3, 8),
        DateTime(2026, 3, 8),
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

  test('非跨日本地范围不判定为跨日', () {
    final schedule = TaskSchedule(
      time: TaskTime(
        startTime: DateTime(2026, 3, 8, 4, 30),
        endTime: DateTime(2026, 3, 8, 7, 30),
      ),
    );

    expect(domain.isCrossDay(schedule), isFalse);
  });

  test('日历拖拽按目标本地墙上时间平移时间点任务', () {
    final source = TaskTime(startTime: DateTime(2026, 7, 30, 9));

    final moved = domain.moveToWallTime(source, DateTime(2026, 8, 1, 9));

    expect(moved.startTime, DateTime.utc(2026, 8, 1, 9));
    expect(moved.endTime, isNull);
    expect(
      domain.wallAnchor(TaskSchedule(time: moved)),
      DateTime.utc(2026, 8, 1, 9),
    );
  });

  test('日历拖拽时间段保留本地时分与持续时长', () {
    final source = TaskTime(
      startTime: DateTime(2026, 3, 7, 6, 30),
      endTime: DateTime(2026, 3, 7, 8),
    );

    final moved = domain.moveToWallTime(source, DateTime(2026, 3, 8, 3, 30));

    expect(moved.startTime, DateTime.utc(2026, 3, 8, 3, 30));
    expect(moved.endTime, DateTime.utc(2026, 3, 8, 5));
    expect(
      moved.endTime!.difference(moved.startTime!),
      const Duration(minutes: 90),
    );
  });
}
