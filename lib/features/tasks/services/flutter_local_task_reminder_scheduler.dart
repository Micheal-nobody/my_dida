import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/tasks/models/task_reminder_plan.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';

class FlutterLocalTaskReminderScheduler implements TaskReminderSchedulerPort {
  FlutterLocalTaskReminderScheduler({NotificationService? notificationService})
    : _notificationService =
          notificationService ?? getIt<NotificationService>();

  final NotificationService _notificationService;

  @override
  Future<void> schedule(TaskReminderPlan plan) async {
    final canNotify = await _notificationService.ensureNotificationPermission();
    if (!canNotify) {
      return;
    }

    final scheduleMode = await _notificationService.resolveScheduleMode();
    await _notificationService.plugin.zonedSchedule(
      id: plan.notificationId ?? plan.taskId,
      title: plan.title,
      body: plan.body,
      scheduledDate: _notificationService.toTzDateTime(plan.triggerAt),
      notificationDetails: _notificationService
          .buildTaskReminderNotificationDetails(),
      androidScheduleMode: scheduleMode,
      payload: plan.taskId.toString(),
    );
  }

  @override
  Future<void> cancelByTaskId(int taskId) async {
    await _notificationService.plugin.cancel(id: taskId);
    for (int i = 0; i < 10; i++) {
      await _notificationService.plugin.cancel(id: taskId * 10 + i);
    }
  }

  @override
  Future<void> cancelAll() => _notificationService.plugin.cancelAll();
}
