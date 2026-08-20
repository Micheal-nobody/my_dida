import 'package:isar_community/isar.dart';

part 'task_time.g.dart';

enum TaskTimeMode { fixed, floating, allDay }

enum TaskScheduleKind { unscheduled, deadline, range }

@embedded
class TaskTime {
  TaskTime({
    DateTime? startTime,
    DateTime? endTime,
    this.timezone = 'UTC',
    this.isAllDay = false,
    this.isFloating = false,
  }) {
    this.startTime = startTime;
    this.endTime = endTime;
    validate();
  }

  factory TaskTime.fromWallClock({
    DateTime? startTime,
    DateTime? endTime,
    String timezone = 'UTC',
    bool isAllDay = false,
  }) => TaskTime(
    startTime: _wallValue(startTime),
    endTime: _wallValue(endTime),
    timezone: timezone,
    isAllDay: isAllDay,
  );

  int? startValue;
  int? endValue;
  String timezone;
  bool isAllDay;
  bool isFloating;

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
    if (!isAllDay && !isFloating) return value.toUtc().microsecondsSinceEpoch;
    return DateTime.utc(
      value.year,
      value.month,
      value.day,
      value.hour,
      value.minute,
      value.second,
      value.millisecond,
      value.microsecond,
    ).microsecondsSinceEpoch;
  }

  static DateTime? _wallValue(DateTime? value) => value == null
      ? null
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

  void validate() {
    if (isAllDay && isFloating) {
      throw ArgumentError('TaskTime 的全天与浮动模式不能同时启用');
    }
    if (startTime != null && endTime == null) {
      throw ArgumentError('TaskTime 不允许只有开始时间而没有结束时间');
    }
    if (timezone.trim().isEmpty ||
        (!timezone.contains('/') && timezone != 'UTC' && timezone != 'GMT')) {
      throw ArgumentError.value(timezone, 'timezone', '必须是 IANA 时区名称');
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
  TaskTimeMode get mode => isAllDay
      ? TaskTimeMode.allDay
      : isFloating
      ? TaskTimeMode.floating
      : TaskTimeMode.fixed;

  @ignore
  TaskScheduleKind get scheduleKind => startTime == null
      ? endTime == null
            ? TaskScheduleKind.unscheduled
            : TaskScheduleKind.deadline
      : TaskScheduleKind.range;

  TaskTime copyWith({
    DateTime? startTime,
    DateTime? endTime,
    bool clearStartTime = false,
    bool clearEndTime = false,
    String? timezone,
    bool? isAllDay,
    bool? isFloating,
  }) => TaskTime(
    startTime: clearStartTime ? null : startTime ?? this.startTime,
    endTime: clearEndTime ? null : endTime ?? this.endTime,
    timezone: timezone ?? this.timezone,
    isAllDay: isAllDay ?? this.isAllDay,
    isFloating: isFloating ?? this.isFloating,
  );
}
