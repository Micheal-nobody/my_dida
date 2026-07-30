import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';

/// 一次完整、可共同校验和生效的任务排期。
class TaskSchedule {
  TaskSchedule({
    required this.time,
    RepeatPattern? repeat,
    this.notificationEnabled = false,
    this.reminderOffsets = const [],
    this.allDayReminders = const [],
  }) : repeat = repeat ?? const RepeatPattern.none();

  factory TaskSchedule.unscheduled({String timezone = 'UTC'}) =>
      TaskSchedule(time: TaskTime(timezone: timezone));

  factory TaskSchedule.fromTask(Task task) => TaskSchedule(
    time: task.time.copyWith(),
    repeat: task.rrule,
    notificationEnabled: task.notificationEnabled,
    reminderOffsets: task.reminderOffsets.isNotEmpty
        ? List<int>.from(task.reminderOffsets)
        : task.reminderOffsetMinutes == null
        ? const []
        : [task.reminderOffsetMinutes!],
    allDayReminders: task.allDayReminders.map((item) => item.copy()).toList(),
  );

  final TaskTime time;
  final RepeatPattern repeat;
  final bool notificationEnabled;
  final List<int> reminderOffsets;
  final List<AllDayReminder> allDayReminders;

  TaskSchedule copyWith({
    TaskTime? time,
    RepeatPattern? repeat,
    bool? notificationEnabled,
    List<int>? reminderOffsets,
    List<AllDayReminder>? allDayReminders,
  }) => TaskSchedule(
    time: time ?? this.time.copyWith(),
    repeat: repeat ?? this.repeat,
    notificationEnabled: notificationEnabled ?? this.notificationEnabled,
    reminderOffsets: reminderOffsets ?? List<int>.from(this.reminderOffsets),
    allDayReminders:
        allDayReminders ??
        this.allDayReminders.map((item) => item.copy()).toList(),
  );
}
