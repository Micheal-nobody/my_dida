import 'package:isar_community/isar.dart';

part 'task_time.g.dart';

@embedded
class TaskTime {
  TaskTime({
    this.startTime,
    this.endTime,
    this.timezone = 'Asia/Shanghai',
    this.isAllDay = false,
    this.isFloating = false,
  }) {
    validate();
  }

  DateTime? startTime;
  DateTime? endTime;
  String timezone;
  bool isAllDay;
  bool isFloating;

  void validate() {
    if (startTime != null && endTime == null) {
      throw ArgumentError('TaskTime 不允许只有开始时间而没有结束时间');
    }
    if (timezone.trim().isEmpty ||
        (!timezone.contains('/') && timezone != 'UTC' && timezone != 'GMT')) {
      throw ArgumentError.value(timezone, 'timezone', '必须是 IANA 时区名称');
    }
  }

  TaskTime copyWith({
    DateTime? startTime,
    DateTime? endTime,
    String? timezone,
    bool? isAllDay,
    bool? isFloating,
  }) => TaskTime(
    startTime: startTime ?? this.startTime,
    endTime: endTime ?? this.endTime,
    timezone: timezone ?? this.timezone,
    isAllDay: isAllDay ?? this.isAllDay,
    isFloating: isFloating ?? this.isFloating,
  );
}
