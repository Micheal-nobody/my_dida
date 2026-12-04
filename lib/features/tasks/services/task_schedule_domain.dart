import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';

class TaskScheduleDomainException implements Exception {
  const TaskScheduleDomainException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 任务排期的纯领域查询：直接使用存储的本地钟表时间。
class TaskScheduleDomain {
  const TaskScheduleDomain();

  DateTime? wallAnchor(TaskSchedule schedule) => schedule.time.startTime;

  TaskTime moveToWallTime(TaskTime source, DateTime targetWallTime) {
    if (source.scheduleKind == TaskScheduleKind.unscheduled) {
      throw const TaskScheduleDomainException('无排期任务没有可移动的时间');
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
    final start = wall;
    final end = source.scheduleKind == TaskScheduleKind.range
        ? start.add(source.endTime!.difference(source.startTime!))
        : null;
    return TaskTime(startTime: start, endTime: end, isAllDay: source.isAllDay);
  }

  TaskTime projectOccurrence(TaskSchedule schedule, DateTime occurrenceDate) {
    final anchor = wallAnchor(schedule);
    if (anchor == null) {
      throw const TaskScheduleDomainException('无排期任务没有重复发生时间');
    }
    final occurrenceWall = DateTime.utc(
      occurrenceDate.year,
      occurrenceDate.month,
      occurrenceDate.day,
      anchor.hour,
      anchor.minute,
      anchor.second,
    );
    if (schedule.time.scheduleKind == TaskScheduleKind.point) {
      return TaskTime(
        startTime: occurrenceWall,
        isAllDay: schedule.time.isAllDay,
      );
    }

    final originalStart = schedule.time.startTime!;
    final originalEnd = schedule.time.endTime!;
    final occurrenceEnd = occurrenceWall.add(
      originalEnd.difference(originalStart),
    );
    return TaskTime(
      startTime: occurrenceWall,
      endTime: occurrenceEnd,
      isAllDay: schedule.time.isAllDay,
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
    return (start, end);
  }
}
