import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/services/task_lifecycle_manager.dart';

mixin TaskLifecycleMinix {
  late final TaskLifecycleManager _taskLifecycleManager;

  Future<void> updateTaskIsDone(Task task, bool value) async {
    await _taskLifecycleManager.updateTaskIsDone(task, value);
  }

  Future<void> updateTitle(Task task, String newTitle) async {
    await _taskLifecycleManager.updateTitle(task, newTitle);
  }

  Future<void> updateDescription(Task task, String newDesc) async {
    await _taskLifecycleManager.updateDescription(task, newDesc);
  }

  Future<void> updatePriority(Task task, TaskPriority newPriority) async {
    await _taskLifecycleManager.updatePriority(task, newPriority);
  }

  Future<void> toggleCheckpoint(Task task, int index, bool value) async {
    await _taskLifecycleManager.toggleCheckpoint(task, index, value);
  }

  Future<void> renameCheckpoint(Task task, int index, String newName) async {
    await _taskLifecycleManager.renameCheckpoint(task, index, newName);
  }

  Future<void> addCheckpoint(Task task) async {
    await _taskLifecycleManager.addCheckpoint(task);
  }

  Future<void> removeCheckpoint(Task task, int index) async {
    await _taskLifecycleManager.removeCheckpoint(task, index);
  }

  Future<void> associateMainTask(Task subTask, Task mainTask) async {
    await _taskLifecycleManager.associateMainTask(subTask, mainTask);
  }

  Future<void> copyTask(Task originalTask) async {
    await _taskLifecycleManager.copyTask(originalTask);
  }

  Future<void> togglePin(Task task) async {
    await _taskLifecycleManager.togglePin(task);
  }

  Future<int> createSubTask(
    Task parent, {
    String name = UIStrings.subTask,
  }) async => _taskLifecycleManager.createSubTask(parent, name: name);

  Future<TaskMutationResult> applyTaskSchedule(
    Task task,
    TaskSchedule schedule,
  ) => _taskLifecycleManager.applyTaskSchedule(task, schedule);
}
