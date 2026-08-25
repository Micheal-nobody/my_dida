import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_notification_configuration.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';

/// 一次完整、可共同校验和生效的任务排期。
class TaskSchedule {
  TaskSchedule({
    required this.time,
    RepeatPattern? repeat,
    List<TaskNotificationConfiguration> notifications = const [],
    bool? notificationEnabled,
    List<int> reminderOffsets = const [],
    List<AllDayReminder> allDayReminders = const [],
  }) : repeat = repeat ?? const RepeatPattern.none(),
       notifications = notifications.isNotEmpty
           ? List.of(notifications)
           : notificationEnabled == true
           ? [
               ...reminderOffsets.map(
                 (offset) =>
                     TaskNotificationConfiguration.timed(offsetMinutes: offset),
               ),
               ...allDayReminders.map(
                 (reminder) => TaskNotificationConfiguration.allDay(
                   daysBefore: reminder.daysBefore,
                   hour: reminder.hour,
                   minute: reminder.minute,
                   preferredUtcOffsetMinutes:
                       reminder.preferredUtcOffsetMinutes,
                 ),
               ),
             ]
           : const [];

  factory TaskSchedule.unscheduled({String timezone = 'UTC'}) =>
      TaskSchedule(time: TaskTime(timezone: timezone));

  factory TaskSchedule.fromTask(
    Task task, {
    List<TaskNotificationConfiguration> notifications = const [],
  }) => TaskSchedule(
    time: task.time.copyWith(),
    repeat: task.rrule,
    notifications: notifications.isEmpty
        ? List.of(task.initialNotifications)
        : List.of(notifications),
  );

  final TaskTime time;
  final RepeatPattern repeat;
  final List<TaskNotificationConfiguration> notifications;

  bool get notificationEnabled => notifications.isNotEmpty;

  List<int> get reminderOffsets => notifications
      .where((item) => item.offsetMinutes != null)
      .map((item) => item.offsetMinutes!)
      .toList();

  List<AllDayReminder> get allDayReminders => notifications
      .where((item) => item.daysBefore != null)
      .map(
        (item) => AllDayReminder(
          daysBefore: item.daysBefore!,
          hour: item.hour!,
          minute: item.minute!,
          preferredUtcOffsetMinutes: item.preferredUtcOffsetMinutes,
        ),
      )
      .toList();

  TaskSchedule copyWith({
    TaskTime? time,
    RepeatPattern? repeat,
    List<TaskNotificationConfiguration>? notifications,
    bool? notificationEnabled,
    List<int>? reminderOffsets,
    List<AllDayReminder>? allDayReminders,
  }) => TaskSchedule(
    time: time ?? this.time.copyWith(),
    repeat: repeat ?? this.repeat,
    notifications: notificationEnabled == false
        ? const []
        : notifications ??
              ((reminderOffsets != null || allDayReminders != null)
                  ? const []
                  : List.of(this.notifications)),
    notificationEnabled: notificationEnabled ?? this.notificationEnabled,
    reminderOffsets: reminderOffsets ?? this.reminderOffsets,
    allDayReminders: allDayReminders ?? this.allDayReminders,
  );
}
