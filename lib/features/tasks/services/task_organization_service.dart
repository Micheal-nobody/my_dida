import 'package:isar_community/isar.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_mutation_support.dart';

class TaskOrganizationService extends TaskMutationSupport {
  TaskOrganizationService(TaskRepository taskRepository)
    : super(taskRepository);

  static const orderGap = 65536;

  Future<TaskMutationResult> setPinned(int taskId, bool pinned) async {
    final task = await load(taskId);
    if (task.isPinned == pinned) {
      return TaskMutationResult(
        primaryTaskId: task.id,
        revisions: {task.id: task.revision},
      );
    }
    task.isPinned = pinned;
    return save(task);
  }

  Future<TaskMutationResult> moveTree(
    int rootTaskId, {
    required int targetChecklistId,
    int? targetColumnId,
    int targetIndex = 0,
  }) async {
    final root = await load(rootTaskId);
    final affected = <Task>[];
    await taskRepository.isar.writeTxn(() async {
      if (targetColumnId != null) {
        final column = await taskRepository.isar.checklistColumns.get(
          targetColumnId,
        );
        if (column == null || column.checklistId != targetChecklistId) {
          throw StateError('目标列不属于目标清单');
        }
      }
      final tree = await _tree(root);
      final targets = await _topLevelTasks(targetChecklistId, targetColumnId);
      root.sortOrder = _orderAt(targetIndex, targets);
      for (final task in tree) {
        task
          ..checklistId = targetChecklistId
          ..columnId = targetColumnId
          ..revision = task.revision + 1;
      }
      root.parentTaskId = null;
      affected.addAll(tree);
      await taskRepository.collection.putAll(tree);
    });
    return TaskMutationResult(
      primaryTaskId: rootTaskId,
      revisions: {for (final task in affected) task.id: task.revision},
      undo: TaskMutationUndo(
        kind: 'organization',
        taskIds: affected.map((task) => task.id).toList(),
      ),
    );
  }

  Future<TaskMutationResult> attachToParent(
    int taskId,
    int parentTaskId,
  ) async {
    final parent = await load(parentTaskId);
    final tree = await _tree(await load(taskId));
    for (final task in tree) {
      task
        ..checklistId = parent.checklistId
        ..columnId = null
        ..revision = task.revision + 1;
    }
    tree.first.parentTaskId = parent.id;
    await taskRepository.insertAll(tree);
    return TaskMutationResult(
      primaryTaskId: taskId,
      revisions: {for (final task in tree) task.id: task.revision},
    );
  }

  Future<List<Task>> _tree(Task root) async {
    final result = <Task>[];
    Future<void> collect(Task task) async {
      result.add(task);
      final children = await taskRepository.collection
          .where()
          .parentTaskIdEqualTo(task.id)
          .findAll();
      for (final child in children) await collect(child);
    }

    await collect(root);
    return result;
  }

  Future<List<Task>> _topLevelTasks(int checklistId, int? columnId) =>
      taskRepository.collection
          .where()
          .filter()
          .checklistIdEqualTo(checklistId)
          .and()
          .columnIdEqualTo(columnId)
          .and()
          .parentTaskIdIsNull()
          .and()
          .deletedAtIsNull()
          .findAll();

  int _orderAt(int targetIndex, List<Task> tasks) {
    tasks.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final index = targetIndex.clamp(0, tasks.length);
    if (tasks.isEmpty) return 0;
    if (index == 0) return tasks.first.sortOrder - orderGap;
    if (index == tasks.length) return tasks.last.sortOrder + orderGap;
    final previous = tasks[index - 1].sortOrder;
    final next = tasks[index].sortOrder;
    return previous + ((next - previous) ~/ 2);
  }
}
