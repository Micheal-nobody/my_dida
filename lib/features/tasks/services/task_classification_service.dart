import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_mutation_support.dart';

class TaskClassificationService extends TaskMutationSupport {
  TaskClassificationService(TaskRepository taskRepository)
    : super(taskRepository);

  Future<TaskMutationResult> setPriority(
    int taskId,
    TaskPriority priority, {
    int? expectedRevision,
  }) async {
    final task = await load(taskId, expectedRevision: expectedRevision);
    task.priority = priority;
    return save(task);
  }

  Future<TaskMutationResult> replaceTags(
    int taskId,
    List<String> tags, {
    int? expectedRevision,
  }) async {
    final task = await load(taskId, expectedRevision: expectedRevision);
    task.tags = List.unmodifiable(tags);
    return save(task);
  }
}
