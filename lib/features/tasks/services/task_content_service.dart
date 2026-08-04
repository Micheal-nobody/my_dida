import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_mutation_support.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/validators/task_validator.dart';

class TaskContentService extends TaskMutationSupport {
  TaskContentService(TaskRepository taskRepository, {this.reminderService})
    : super(taskRepository);

  final TaskReminderService? reminderService;

  Future<TaskMutationResult> rename(
    int taskId,
    String title, {
    int? expectedRevision,
  }) async {
    TaskValidator.validateTaskName(title);
    final task = await load(taskId, expectedRevision: expectedRevision);
    task.name = title.trim();
    return _saveAndSync(task);
  }

  Future<TaskMutationResult> changeDescription(
    int taskId,
    String description, {
    int? expectedRevision,
  }) async {
    TaskValidator.validateTaskDescription(description);
    final task = await load(taskId, expectedRevision: expectedRevision);
    task.description = description.trim();
    return _saveAndSync(task);
  }

  Future<TaskMutationResult> replaceCheckpoints(
    int taskId,
    List<CheckPoint> checkpoints, {
    int? expectedRevision,
  }) async {
    final task = await load(taskId, expectedRevision: expectedRevision);
    task.checkpoints = checkpoints
        .map((item) => CheckPoint(name: item.name, isDone: item.isDone))
        .toList();
    return save(task);
  }

  Future<TaskMutationResult> _saveAndSync(Task task) async {
    final result = await save(task);
    final service = reminderService;
    if (service == null) return result;
    try {
      await service.syncReminder(task);
      return result;
    } catch (error) {
      return TaskMutationResult(
        primaryTaskId: result.primaryTaskId,
        revisions: result.revisions,
        warnings: [
          TaskMutationWarning(
            type: TaskMutationWarningType.reminderSync,
            message: '任务内容已保存，但提醒同步失败：$error',
          ),
        ],
      );
    }
  }
}
