import 'package:my_dida/features/tasks/models/task_reminder_plan.dart';

abstract class TaskReminderSchedulerPort {
  Future<void> schedule(TaskReminderPlan plan);

  Future<void> cancelByNotificationId(int notificationId);

  Future<void> cancelByTaskId(int taskId);

  Future<void> cancelAllTaskReminders();
}
