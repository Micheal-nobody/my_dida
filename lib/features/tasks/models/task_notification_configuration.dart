import 'package:my_dida/features/tasks/models/notification.dart';

class TaskNotificationConfiguration {
  const TaskNotificationConfiguration.timed({
    this.notificationId,
    required int this.offsetMinutes,
  }) : kind = NotificationKind.timedTask,
       daysBefore = null,
       hour = null,
       minute = null,
       preferredUtcOffsetMinutes = null,
       triggerAt = null;

  const TaskNotificationConfiguration.allDay({
    this.notificationId,
    required int this.daysBefore,
    required int this.hour,
    required int this.minute,
    this.preferredUtcOffsetMinutes,
  }) : kind = NotificationKind.allDayTask,
       offsetMinutes = null,
       triggerAt = null;

  const TaskNotificationConfiguration.snoozed({
    this.notificationId,
    required DateTime this.triggerAt,
  }) : kind = NotificationKind.snoozedTask,
       offsetMinutes = null,
       daysBefore = null,
       hour = null,
       minute = null,
       preferredUtcOffsetMinutes = null;

  factory TaskNotificationConfiguration.fromNotification(
    Notification notification,
  ) => switch (notification.kind) {
    NotificationKind.timedTask => TaskNotificationConfiguration.timed(
      notificationId: notification.id,
      offsetMinutes: notification.offsetMinutes!,
    ),
    NotificationKind.allDayTask => TaskNotificationConfiguration.allDay(
      notificationId: notification.id,
      daysBefore: notification.daysBefore!,
      hour: notification.hour!,
      minute: notification.minute!,
      preferredUtcOffsetMinutes: notification.preferredUtcOffsetMinutes,
    ),
    NotificationKind.snoozedTask => TaskNotificationConfiguration.snoozed(
      notificationId: notification.id,
      triggerAt: notification.triggerAt!,
    ),
    NotificationKind.pomodoro => throw ArgumentError('番茄钟通知不能转换为任务提醒配置'),
  };

  final int? notificationId;
  final NotificationKind kind;
  final int? offsetMinutes;
  final int? daysBefore;
  final int? hour;
  final int? minute;
  final int? preferredUtcOffsetMinutes;
  final DateTime? triggerAt;

  bool sameSemantics(TaskNotificationConfiguration other) =>
      kind == other.kind &&
      offsetMinutes == other.offsetMinutes &&
      daysBefore == other.daysBefore &&
      hour == other.hour &&
      minute == other.minute &&
      preferredUtcOffsetMinutes == other.preferredUtcOffsetMinutes &&
      triggerAt == other.triggerAt;

  Notification toNotification() => Notification(
    kind: kind,
    offsetMinutes: offsetMinutes,
    daysBefore: daysBefore,
    hour: hour,
    minute: minute,
    preferredUtcOffsetMinutes: preferredUtcOffsetMinutes,
    triggerAt: triggerAt,
  );
}
