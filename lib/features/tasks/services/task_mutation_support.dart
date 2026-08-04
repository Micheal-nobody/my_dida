import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';

class TaskRevisionConflict implements Exception {
  const TaskRevisionConflict({
    required this.taskId,
    required this.expected,
    required this.actual,
  });

  final int taskId;
  final int expected;
  final int actual;
}

abstract class TaskMutationSupport {
  TaskMutationSupport(this.taskRepository);

  final TaskRepository taskRepository;

  Future<Task> load(int taskId, {int? expectedRevision}) async {
    final task = await taskRepository.selectById(taskId);
    if (task == null) throw StateError('任务不存在：$taskId');
    if (expectedRevision != null && task.revision != expectedRevision) {
      throw TaskRevisionConflict(
        taskId: taskId,
        expected: expectedRevision,
        actual: task.revision,
      );
    }
    return task;
  }

  Future<TaskMutationResult> save(Task task) async {
    task.revision++;
    await taskRepository.update(task);
    return TaskMutationResult(
      primaryTaskId: task.id,
      revisions: {task.id: task.revision},
    );
  }
}
