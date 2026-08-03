import 'package:isar_community/isar.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/tasks/models/task.dart';

/// 任务容器归属与稀疏排序的领域模块。
class TaskOrganizationManager {
  TaskOrganizationManager({required this.isar});

  static const int orderGap = 65536;
  final Isar isar;
  List<_TaskPosition>? _lastTreeMove;

  bool get canUndoTreeMove => _lastTreeMove != null;

  // Future<void> moveTopLevelTask({
  //   required int taskId,
  //   required int checklistId,
  //   required int? targetColumnId,
  //   required int targetIndex,
  //   required ChecklistSortMode sortMode,
  // }) async {
  //   if (sortMode != ChecklistSortMode.custom) {
  //     throw StateError('计算排序下不能拖动任务');
  //   }
  //   await isar.writeTxn(() async {
  //     final task = await isar.tasks.get(taskId);
  //     if (task == null || task.deletedAt != null) throw StateError('任务不存在');
  //     if (task.parentTaskId != null) throw StateError('子任务不能独立跨列移动');
  //     if (task.checklistId != checklistId) throw StateError('不能通过拖动跨清单移动');
  //
  //     // 获取该列下的所有任务
  //     final targetColumnTasks = await _topLevelContainer(
  //       task.checklistId!,
  //       targetColumnId,
  //     );
  //     await _place(task, targetColumnTasks, targetIndex, columnId: targetColumnId);
  //   });
  // }

  // Future<void> reorderChild({
  //   required int taskId,
  //   required int parentTaskId,
  //   required int targetIndex,
  //   required ChecklistSortMode sortMode,
  // }) async {
  //   if (sortMode != ChecklistSortMode.custom) {
  //     throw StateError('计算排序下不能拖动任务');
  //   }
  //   await isar.writeTxn(() async {
  //     final task = await isar.tasks.get(taskId);
  //     if (task == null || task.parentTaskId != parentTaskId) {
  //       throw StateError('子任务只能在同一父任务内排序');
  //     }
  //     final siblings = await isar.tasks
  //         .where()
  //         .parentTaskIdEqualTo(parentTaskId)
  //         .sortBySortOrder()
  //         .findAll();
  //     await _place(task, siblings, targetIndex, columnId: null);
  //   });
  // }

  Future<void> moveTreeToChecklist(
    int rootTaskId,
    int targetChecklistId, {
    int? targetColumnId,
  }) async {
    List<_TaskPosition>? snapshot;
    await isar.writeTxn(() async {
      final root = await isar.tasks.get(rootTaskId);
      if (root == null || root.parentTaskId != null) {
        throw StateError('只能移动顶层任务树');
      }
      if (targetColumnId != null) {
        final column = await isar.checklistColumns.get(targetColumnId);
        if (column == null || column.checklistId != targetChecklistId) {
          throw StateError('目标列不属于目标清单');
        }
      }
      final tree = <Task>[];
      await _collectTree(root, tree);
      snapshot = tree.map(_TaskPosition.fromTask).toList();
      final target = await _topLevelContainer(
        targetChecklistId,
        targetColumnId,
      );
      final nextOrder = target.isEmpty ? 0 : target.last.sortOrder + orderGap;
      root
        ..checklistId = targetChecklistId
        ..columnId = targetColumnId
        ..sortOrder = nextOrder;
      for (final descendant in tree.skip(1)) {
        descendant
          ..checklistId = targetChecklistId
          ..columnId = null;
      }
      await isar.tasks.put(root);
      await isar.tasks.putAll(tree.skip(1).toList());
    });
    _lastTreeMove = snapshot;
  }

  Future<void> undoLastTreeMove() async {
    final snapshot = _lastTreeMove;
    if (snapshot == null) return;
    await isar.writeTxn(() async {
      final restored = <Task>[];
      for (final position in snapshot) {
        final task = await isar.tasks.get(position.id);
        if (task == null) throw StateError('无法撤销：任务已不存在');
        task
          ..checklistId = position.checklistId
          ..columnId = position.columnId
          ..sortOrder = position.sortOrder
          ..parentTaskId = position.parentTaskId;
        restored.add(task);
      }
      await isar.tasks.putAll(restored);
    });
    _lastTreeMove = null;
  }

  Future<List<Task>> _topLevelContainer(int checklistId, int? columnId) async {
    // 该清单 && 没有父任务 && 未被删除 的所有任务
    final all = await isar.tasks
        .where()
        .filter()
        .checklistIdEqualTo(checklistId)
        .and()
        .parentTaskIdIsNull()
        .and()
        .deletedAtIsNull()
        .findAll();

    // 提取目标列的所有任务
    return all.where((task) => task.columnId == columnId).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  Future<void> _place(
    Task task,
    List<Task> columnTasks,
    int targetIndex, {
    required int? columnId,
  }) async {
    columnTasks.removeWhere((item) => item.id == task.id);

    final index = targetIndex.clamp(0, columnTasks.length);
    final int? order = genOrder(index, columnTasks);

    // 如果 order 不存在，则更新 column 下所有的任务的 order
    if (order == null) {
      columnTasks.insert(index, task);
      for (var i = 0; i < columnTasks.length; i++) {
        columnTasks[i].sortOrder = i * orderGap;
      }
      task.columnId = columnId;
      await isar.tasks.putAll(columnTasks);
    } else {
      task
        ..columnId = columnId
        ..sortOrder = order;
      await isar.tasks.put(task);
    }
  }

  int? genOrder(int index, List<Task> items) {
    final previous = index == 0 ? null : items[index - 1].sortOrder;
    final next = index == items.length ? null : items[index].sortOrder;

    if (previous == null && next == null) {
      return 0;
    } else if (previous == null && next! > -0x7fffffffffffffff + orderGap) {
      return next - orderGap;
    } else if (next == null && previous! < 0x7fffffffffffffff - orderGap) {
      return previous + orderGap;
    } else if (next! - previous! > 1) {
      return previous + ((next - previous) ~/ 2);
    }
    return null;
  }

  Future<void> _collectTree(Task task, List<Task> result) async {
    result.add(task);
    final children = await isar.tasks
        .where()
        .parentTaskIdEqualTo(task.id)
        .sortBySortOrder()
        .findAll();
    for (final child in children) {
      await _collectTree(child, result);
    }
  }
}

class _TaskPosition {
  const _TaskPosition(
    this.id,
    this.checklistId,
    this.columnId,
    this.sortOrder,
    this.parentTaskId,
  );

  factory _TaskPosition.fromTask(Task task) => _TaskPosition(
    task.id,
    task.checklistId,
    task.columnId,
    task.sortOrder,
    task.parentTaskId,
  );
  final int id;
  final int? checklistId;
  final int? columnId;
  final int sortOrder;
  final int? parentTaskId;
}
