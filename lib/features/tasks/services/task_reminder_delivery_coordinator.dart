import 'package:my_dida/features/tasks/models/task.dart';

/// 任务变更与应用生命周期共享的提醒投递入口。
abstract class TaskReminderDeliveryCoordinator {
  Future<void> syncTask(Task task);

  Future<void> cancelTask(int taskId);

  Future<void> cancelNotification(int notificationId);
}
