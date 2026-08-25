import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';

/// 任务排期的纯领域查询：调用方不再自行解释存储时间。
class TaskScheduleDomain {
  TaskScheduleDomain({TaskTimeDomain? timeDomain})
    : _timeDomain = timeDomain ?? TaskTimeDomain();

  final TaskTimeDomain _timeDomain;

  DateTime? wallAnchor(TaskSchedule schedule) {
    final value = schedule.time.startTime;
    if (value == null) return null;
    return schedule.time.mode == TaskTimeMode.fixed
        ? _timeDomain.utcToWall(value, schedule.time.timezone)
        : value;
  }

  /// 将日历上的墙上时间按任务自身时区解释为新排期。
  TaskTime moveToWallTime(
    TaskTime source,
    DateTime targetWallTime, {
    bool allDayAsFloating = false,
  }) {
    if (source.scheduleKind == TaskScheduleKind.unscheduled) {
      throw const TaskTimeDomainException('无排期任务没有可移动的时间');
    }
    final wall = DateTime.utc(
      targetWallTime.year,
      targetWallTime.month,
      targetWallTime.day,
      targetWallTime.hour,
      targetWallTime.minute,
      targetWallTime.second,
      targetWallTime.millisecond,
      targetWallTime.microsecond,
    );
    final floating = source.mode == TaskTimeMode.allDay
        ? allDayAsFloating
        : source.mode == TaskTimeMode.floating;
    final start = floating
        ? wall
        : _timeDomain.resolveAutomaticOccurrence(wall, source.timezone);
    final end = source.scheduleKind == TaskScheduleKind.range
        ? start.add(source.endTime!.difference(source.startTime!))
        : null;
    return TaskTime(
      startTime: start,
      endTime: end,
      timezone: source.timezone,
      isFloating: floating,
    );
  }

  TaskTime projectOccurrence(TaskSchedule schedule, DateTime occurrenceDate) {
    final anchor = wallAnchor(schedule);
    if (anchor == null) {
      throw const TaskTimeDomainException('无排期任务没有重复发生时间');
    }
    final occurrenceWall = DateTime.utc(
      occurrenceDate.year,
      occurrenceDate.month,
      occurrenceDate.day,
      anchor.hour,
      anchor.minute,
      anchor.second,
    );
    final occurrenceAnchor = schedule.time.mode == TaskTimeMode.fixed
        ? _timeDomain.resolveAutomaticOccurrence(
            occurrenceWall,
            schedule.time.timezone,
          )
        : occurrenceWall;
    if (schedule.time.scheduleKind == TaskScheduleKind.point) {
      return TaskTime(
        startTime: occurrenceAnchor,
        timezone: schedule.time.timezone,
        isAllDay: schedule.time.isAllDay,
        isFloating: schedule.time.isFloating,
      );
    }

    final originalStart = schedule.time.startTime!;
    final originalEnd = schedule.time.endTime!;
    DateTime occurrenceEnd;
    if (schedule.time.mode != TaskTimeMode.fixed) {
      occurrenceEnd = occurrenceAnchor.add(
        originalEnd.difference(originalStart),
      );
    } else {
      final startWall = _timeDomain.utcToWall(
        originalStart,
        schedule.time.timezone,
      );
      final endWall = _timeDomain.utcToWall(
        originalEnd,
        schedule.time.timezone,
      );
      final endOccurrenceWall = occurrenceWall.add(
        endWall.difference(startWall),
      );
      occurrenceEnd = _timeDomain.resolveAutomaticOccurrence(
        endOccurrenceWall,
        schedule.time.timezone,
      );
    }
    return TaskTime(
      startTime: occurrenceAnchor,
      endTime: occurrenceEnd,
      timezone: schedule.time.timezone,
      isAllDay: schedule.time.isAllDay,
      isFloating: schedule.time.isFloating,
    );
  }

  bool isCrossDay(TaskSchedule schedule) {
    final range = wallRange(schedule);
    if (range == null) return false;
    final (start, end) = range;
    return start.year != end.year ||
        start.month != end.month ||
        start.day != end.day;
  }

  bool overlapsDateRange(
    TaskSchedule schedule,
    DateTime firstDate,
    DateTime lastDate,
  ) {
    final anchor = wallAnchor(schedule);
    if (anchor == null) return false;
    final range = wallRange(schedule);
    final (start, end) = range ?? (anchor, anchor);
    final startDate = DateTime(start.year, start.month, start.day);
    final endDate = DateTime(end.year, end.month, end.day);
    return !startDate.isAfter(lastDate) && !endDate.isBefore(firstDate);
  }

  (DateTime, DateTime)? wallRange(TaskSchedule schedule) {
    final start = schedule.time.startTime;
    final end = schedule.time.endTime;
    if (start == null || end == null) return null;
    if (schedule.time.mode != TaskTimeMode.fixed) return (start, end);
    return (
      _timeDomain.utcToWall(start, schedule.time.timezone),
      _timeDomain.utcToWall(end, schedule.time.timezone),
    );
  }
}
