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
      id: plan.notificationId,
      title: plan.title,
      body: plan.body,
      scheduledDate: _notificationService.toTzDateTime(plan.triggerAt),
      notificationDetails: _notificationService
          .buildTaskReminderNotificationDetails(),
      androidScheduleMode: scheduleMode,
      payload: 'task:${plan.taskId}:${plan.notificationId}',
    );
  }

  @override
  Future<void> cancelByNotificationId(int notificationId) =>
      _notificationService.plugin.cancel(id: notificationId);

  @override
  Future<void> cancelByTaskId(int taskId) async {
    final requests = await _notificationService.plugin
        .pendingNotificationRequests();
    for (final request in requests) {
      final payload = request.payload ?? '';
      if (payload.startsWith('task:$taskId:') || payload == '$taskId') {
        await _notificationService.plugin.cancel(id: request.id);
      }
    }
  }

  @override
  Future<void> cancelAllTaskReminders() async {
    final requests = await _notificationService.plugin
        .pendingNotificationRequests();
    for (final request in requests) {
      final payload = request.payload ?? '';
      if (payload.startsWith('task:') || int.tryParse(payload) != null) {
        await _notificationService.plugin.cancel(id: request.id);
      }
    }
  }
}
