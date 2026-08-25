import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';

void main() {
  final domain = TaskTimeDomain();

  group('TaskTime 不变量', () {
    test('三种模式互斥并识别排期形态', () {
      expect(
        () => TaskTime(isAllDay: true, isFloating: true),
        throwsArgumentError,
      );
      expect(
        TaskTime(timezone: 'UTC').scheduleKind,
        TaskScheduleKind.unscheduled,
      );
      expect(
        TaskTime(startTime: DateTime.utc(2026), timezone: 'UTC').scheduleKind,
        TaskScheduleKind.point,
      );
      expect(
        TaskTime(
          startTime: DateTime.utc(2026),
          endTime: DateTime.utc(2026, 1, 1, 1),
          timezone: 'UTC',
        ).scheduleKind,
        TaskScheduleKind.range,
      );
      expect(
        () => TaskTime(endTime: DateTime.utc(2026), timezone: 'UTC'),
        throwsArgumentError,
      );
      expect(
        () => TaskTime(
          startTime: DateTime.utc(2026),
          endTime: DateTime.utc(2026),
          timezone: 'UTC',
        ),
        throwsArgumentError,
      );
    });

    test('所有时间模式都要求有效的 IANA 时区', () {
      for (final time in [
        () => TaskTime(timezone: 'Mars/Olympus'),
        () => TaskTime(
          startTime: DateTime.utc(2026, 8, 1, 9),
          timezone: 'Mars/Olympus',
        ),
        () => TaskTime(
          startTime: DateTime.utc(2026, 8, 1, 9),
          timezone: 'Mars/Olympus',
          isFloating: true,
        ),
        () => TaskTime(
          startTime: DateTime.utc(2026, 8),
          timezone: 'Mars/Olympus',
          isAllDay: true,
        ),
      ]) {
        expect(time, throwsArgumentError);
      }
    });
  });

  group('IANA 与 DST', () {
    test('不存在的纽约当地时刻被拒绝', () {
      final wall = DateTime.utc(2026, 3, 8, 2, 30);
      expect(
        domain.resolveLocal(wall, 'America/New_York').kind,
        LocalTimeResolutionKind.nonexistent,
      );
      expect(
        () => domain.localToUtc(wall, 'America/New_York'),
        throwsA(isA<TaskTimeDomainException>()),
      );
    });

    test('重复当地时刻要求选择偏移并得到确定瞬间', () {
      final wall = DateTime.utc(2026, 11, 1, 1, 30);
      final resolution = domain.resolveLocal(wall, 'America/New_York');
      expect(resolution.kind, LocalTimeResolutionKind.ambiguous);
      expect(resolution.candidates, hasLength(2));
      expect(
        () => domain.localToUtc(wall, 'America/New_York'),
        throwsA(isA<TaskTimeDomainException>()),
      );
      expect(
        domain.localToUtc(
          wall,
          'America/New_York',
          preferredUtcOffsetMinutes:
              resolution.candidates.last.offset.inMinutes,
        ),
        resolution.candidates.last.utc,
      );
    });

    test('自动实例越过缺口并在重复时刻选择第一次', () {
      expect(
        domain.resolveAutomaticOccurrence(
          DateTime.utc(2026, 3, 8, 2, 30),
          'America/New_York',
        ),
        DateTime.utc(2026, 3, 8, 7, 30),
      );
      final repeated = domain.resolveLocal(
        DateTime.utc(2026, 11, 1, 1, 30),
        'America/New_York',
      );
      expect(
        domain.resolveAutomaticOccurrence(
          DateTime.utc(2026, 11, 1, 1, 30),
          'America/New_York',
        ),
        repeated.candidates.first.utc,
      );
    });

    test('日历型保持当地钟表而时长型保持真实经过时长', () {
      final calendarSecondDay = domain.resolveAutomaticOccurrence(
        DateTime.utc(2026, 3, 9, 2, 30),
        'America/New_York',
      );
      final durationSecondDay = domain.nextDurationOccurrence(
        DateTime.utc(2026, 3, 7, 7, 30),
        const Duration(hours: 48),
      );
      expect(calendarSecondDay, DateTime.utc(2026, 3, 9, 6, 30));
      expect(durationSecondDay, DateTime.utc(2026, 3, 9, 7, 30));
    });
  });

  group('模式与时区转换', () {
    test('固定转浮动保留任务时区墙钟，换时区保持墙钟', () {
      final fixed = TaskTime(
        startTime: DateTime.utc(2026, 7, 1, 16, 30),
        timezone: 'Asia/Tokyo',
      );
      final floating = domain.changeMode(fixed, TaskTimeMode.floating);
      expect(floating.startTime, DateTime.utc(2026, 7, 2, 1, 30));
      expect(
        domain.changeTimezone(floating, 'Europe/Berlin').startTime,
        floating.startTime,
      );
      expect(
        domain.changeTimezone(fixed, 'Europe/Berlin').startTime,
        fixed.startTime,
      );
    });

    test('浮动转固定按任务时区解释', () {
      final floating = TaskTime(
        startTime: DateTime.utc(2026, 7, 2, 9),
        timezone: 'Asia/Tokyo',
        isFloating: true,
      );
      expect(
        domain.changeMode(floating, TaskTimeMode.fixed).startTime,
        DateTime.utc(2026, 7, 2),
      );
    });

    test('全天转非全天必须提供时分', () {
      final allDay = TaskTime(
        startTime: DateTime.utc(2026, 7, 2),
        timezone: 'Europe/Berlin',
        isAllDay: true,
      );
      expect(
        () => domain.changeMode(allDay, TaskTimeMode.fixed),
        throwsA(isA<TaskTimeDomainException>()),
      );
      final fixed = domain.changeMode(
        allDay,
        TaskTimeMode.fixed,
        startWallTime: DateTime.utc(2026, 7, 2, 9),
      );
      expect(fixed.scheduleKind, TaskScheduleKind.point);
      expect(fixed.startTime, DateTime.utc(2026, 7, 2, 7));
      expect(fixed.endTime, isNull);
    });
  });
}
