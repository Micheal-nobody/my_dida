import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/services/task_mutation_support.dart';
import 'package:my_dida/features/tasks/services/task_reminder_delivery_coordinator.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/validators/task_validator.dart';

class TaskContentService extends TaskMutationSupport {
  TaskContentService(
    super.taskRepository, {
    this.reminderService,
    this.reminderCoordinator,
  });

  final TaskReminderService? reminderService;
  final TaskReminderDeliveryCoordinator? reminderCoordinator;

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

  Future<TaskMutationResult> updateCheckpoint(
    int taskId,
    int index,
    CheckPoint value, {
    int? expectedRevision,
  }) async {
    final task = await load(taskId, expectedRevision: expectedRevision);
    _checkIndex(task.checkpoints, index);
    task.checkpoints = _copyCheckpoints(task.checkpoints)
      ..[index] = value.copyWith();
    return save(task);
  }

  Future<TaskMutationResult> removeCheckpoint(
    int taskId,
    int index, {
    int? expectedRevision,
  }) async {
    final task = await load(taskId, expectedRevision: expectedRevision);
    _checkIndex(task.checkpoints, index);
    task.checkpoints = _copyCheckpoints(task.checkpoints)..removeAt(index);
    return save(task);
  }

  Future<TaskMutationResult> appendCheckpoint(
    int taskId,
    CheckPoint value, {
    int? expectedRevision,
  }) async {
    final task = await load(taskId, expectedRevision: expectedRevision);
    task.checkpoints = _copyCheckpoints(task.checkpoints)
      ..add(value.copyWith());
    return save(task);
  }

  Future<TaskMutationResult> submitCheckpointAndAppend(
    int taskId,
    int index,
    CheckPoint value, {
    int? expectedRevision,
  }) async {
    final task = await load(taskId, expectedRevision: expectedRevision);
    _checkIndex(task.checkpoints, index);
    task.checkpoints = _copyCheckpoints(task.checkpoints)
      ..[index] = value.copyWith()
      ..add(CheckPoint());
    return save(task);
  }

  List<CheckPoint> _copyCheckpoints(List<CheckPoint> checkpoints) {
    return checkpoints.map((item) => item.copyWith()).toList();
  }

  void _checkIndex(List<CheckPoint> checkpoints, int index) {
    RangeError.checkValidIndex(index, checkpoints, 'index');
  }

  Future<TaskMutationResult> _saveAndSync(Task task) async {
    final result = await save(task);
    final service = reminderService;
    final coordinator = reminderCoordinator;
    if (service == null && coordinator == null) return result;
    try {
      if (coordinator != null) {
        await coordinator.syncTask(task);
      } else {
        await service!.syncReminder(task);
      }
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
