class TaskReminderPlan {
  TaskReminderPlan({
    required this.taskId,
    required DateTime triggerAt,
    required this.title,
    this.body,
    required this.notificationId,
  }) : triggerAt = triggerAt;

  final int taskId;

  /// 确定的本地时间触发时刻。
  final DateTime triggerAt;
  final String title;
  final String? body;
  final int notificationId;
}
