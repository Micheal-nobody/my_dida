import 'package:isar_community/isar.dart';

part 'task_time.g.dart';

enum TaskScheduleKind { unscheduled, point, range }

/// 任务时间统一按设备本地钟表时间存储，不做任何时区换算。
@embedded
class TaskTime {
  TaskTime({DateTime? startTime, DateTime? endTime, this.isAllDay = false}) {
    this.startTime = startTime;
    this.endTime = endTime;
    validate();
  }

  int? startValue;
  int? endValue;
  bool isAllDay;

  @ignore
  DateTime? get startTime => startValue == null
      ? null
      : DateTime.fromMicrosecondsSinceEpoch(startValue!, isUtc: true);

  set startTime(DateTime? value) => startValue = _encode(value);

  @ignore
  DateTime? get endTime => endValue == null
      ? null
      : DateTime.fromMicrosecondsSinceEpoch(endValue!, isUtc: true);

  set endTime(DateTime? value) => endValue = _encode(value);

  int? _encode(DateTime? value) {
    if (value == null) return null;
    final wall = isAllDay
        ? DateTime.utc(value.year, value.month, value.day)
        : DateTime.utc(
            value.year,
            value.month,
            value.day,
            value.hour,
            value.minute,
            value.second,
            value.millisecond,
            value.microsecond,
          );
    return wall.microsecondsSinceEpoch;
  }

  void validate() {
    if (startTime == null && endTime != null) {
      throw ArgumentError('TaskTime 不允许只有结束时间而没有开始时间');
    }
    if (startTime != null && endTime != null) {
      if (isAllDay) {
        final startDate = DateTime.utc(
          startTime!.year,
          startTime!.month,
          startTime!.day,
        );
        final endDate = DateTime.utc(
          endTime!.year,
          endTime!.month,
          endTime!.day,
        );
        if (endDate.isBefore(startDate)) {
          throw ArgumentError('全天任务的结束日期不能早于开始日期');
        }
      } else if (!endTime!.isAfter(startTime!)) {
        throw ArgumentError('非全天任务的结束时间必须严格晚于开始时间');
      }
    }
  }

  @ignore
  TaskScheduleKind get scheduleKind => startTime == null
      ? TaskScheduleKind.unscheduled
      : endTime == null
      ? TaskScheduleKind.point
      : TaskScheduleKind.range;

  TaskTime copyWith({
    DateTime? startTime,
    DateTime? endTime,
    bool clearStartTime = false,
    bool clearEndTime = false,
    bool? isAllDay,
  }) => TaskTime(
    startTime: clearStartTime ? null : startTime ?? this.startTime,
    endTime: clearEndTime ? null : endTime ?? this.endTime,
    isAllDay: isAllDay ?? this.isAllDay,
  );
}
