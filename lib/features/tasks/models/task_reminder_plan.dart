class TaskReminderPlan {
  TaskReminderPlan({
    required this.taskId,
    required DateTime triggerAt,
    required this.title,
    this.body,
    required this.notificationId,
  }) : triggerAt = triggerAt.toUtc();

  final int taskId;

  /// 确定的 UTC 触发瞬间。
  final DateTime triggerAt;
  final String title;
  final String? body;
  final int notificationId;
}
