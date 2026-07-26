import 'package:my_dida/features/tasks/models/task.dart';

enum TaskMutationWarningType { reminderSync, attachmentCleanup }

class TaskMutationWarning {
  const TaskMutationWarning({required this.type, required this.message});

  final TaskMutationWarningType type;
  final String message;
}

class TaskMutationResult {
  const TaskMutationResult({
    this.primaryTask,
    this.affectedTasks = const [],
    this.warnings = const [],
  });

  final Task? primaryTask;
  final List<Task> affectedTasks;
  final List<TaskMutationWarning> warnings;

  bool get hasWarnings => warnings.isNotEmpty;
}
