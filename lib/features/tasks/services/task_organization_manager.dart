import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/tasks/models/task.dart';

/// 任务容器归属与稀疏排序的领域模块。
class TaskOrganizationManager {
  TaskOrganizationManager({
    Isar? isar,
    Future<void> Function()? transactionProbe,
  }) : _isar = isar ?? getIt<Isar>(),
       _transactionProbe = transactionProbe;

  static const int orderGap = 65536;
  final Isar _isar;
  final Future<void> Function()? _transactionProbe;
  List<_TaskPosition>? _lastTreeMove;

  bool get canUndoTreeMove => _lastTreeMove != null;

  Future<void> moveTopLevelTask({
    required int taskId,
    required int checklistId,
    required int? targetColumnId,
    required int targetIndex,
    required ChecklistSortMode sortMode,
  }) async {
    if (sortMode != ChecklistSortMode.custom) {
      throw StateError('计算排序下不能拖动任务');
    }
    await _isar.writeTxn(() async {
      final task = await _isar.tasks.get(taskId);
      if (task == null || task.deletedAt != null) throw StateError('任务不存在');
      if (task.parentTaskId != null) throw StateError('子任务不能独立跨列移动');
      if (task.checklistId != checklistId) throw StateError('不能通过拖动跨清单移动');
      await _moveWithinContainer(task, targetColumnId, targetIndex);
    });
  }

  Future<void> reorderChild({
    required int taskId,
    required int parentTaskId,
    required int targetIndex,
    required ChecklistSortMode sortMode,
  }) async {
    if (sortMode != ChecklistSortMode.custom) {
      throw StateError('计算排序下不能拖动任务');
    }
    await _isar.writeTxn(() async {
      final task = await _isar.tasks.get(taskId);
      if (task == null || task.parentTaskId != parentTaskId) {
        throw StateError('子任务只能在同一父任务内排序');
      }
      final siblings = await _isar.tasks
          .where()
          .parentTaskIdEqualTo(parentTaskId)
          .sortBySortOrder()
          .findAll();
      await _place(task, siblings, targetIndex, columnId: null);
    });
  }

  Future<void> moveTreeToChecklist(
    int rootTaskId,
    int targetChecklistId, {
    int? targetColumnId,
  }) async {
    List<_TaskPosition>? snapshot;
    await _isar.writeTxn(() async {
      final root = await _isar.tasks.get(rootTaskId);
      if (root == null || root.parentTaskId != null) {
        throw StateError('只能移动顶层任务树');
      }
      if (targetColumnId != null) {
        final column = await _isar.checklistColumns.get(targetColumnId);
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
      await _isar.tasks.put(root);
      await _transactionProbe?.call();
      await _isar.tasks.putAll(tree.skip(1).toList());
    });
    _lastTreeMove = snapshot;
  }

  Future<void> undoLastTreeMove() async {
    final snapshot = _lastTreeMove;
    if (snapshot == null) return;
    await _isar.writeTxn(() async {
      final restored = <Task>[];
      for (final position in snapshot) {
        final task = await _isar.tasks.get(position.id);
        if (task == null) throw StateError('无法撤销：任务已不存在');
        task
          ..checklistId = position.checklistId
          ..columnId = position.columnId
          ..sortOrder = position.sortOrder
          ..parentTaskId = position.parentTaskId;
        restored.add(task);
      }
      await _isar.tasks.putAll(restored);
    });
    _lastTreeMove = null;
  }

  Future<void> _moveWithinContainer(
    Task task,
    int? targetColumnId,
    int targetIndex,
  ) async {
    final target = await _topLevelContainer(task.checklistId!, targetColumnId);
    await _place(task, target, targetIndex, columnId: targetColumnId);
  }

  Future<List<Task>> _topLevelContainer(int checklistId, int? columnId) async {
    final all = await _isar.tasks
        .where()
        .filter()
        .checklistIdEqualTo(checklistId)
        .and()
        .parentTaskIdIsNull()
        .and()
        .deletedAtIsNull()
        .findAll();
    return all.where((task) => task.columnId == columnId).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  Future<void> _place(
    Task task,
    List<Task> items,
    int targetIndex, {
    required int? columnId,
  }) async {
    items.removeWhere((item) => item.id == task.id);
    final index = targetIndex.clamp(0, items.length);
    final previous = index == 0 ? null : items[index - 1].sortOrder;
    final next = index == items.length ? null : items[index].sortOrder;
    int? order;
    if (previous == null && next == null) {
      order = 0;
    } else if (previous == null && next! > -0x7fffffffffffffff + orderGap) {
      order = next - orderGap;
    } else if (next == null && previous! < 0x7fffffffffffffff - orderGap) {
      order = previous + orderGap;
    } else if (next! - previous! > 1) {
      order = previous + ((next - previous) ~/ 2);
    }
    if (order == null) {
      items.insert(index, task);
      for (var i = 0; i < items.length; i++) {
        items[i].sortOrder = i * orderGap;
      }
      task.columnId = columnId;
      await _isar.tasks.putAll(items);
      return;
    }
    task
      ..columnId = columnId
      ..sortOrder = order;
    await _isar.tasks.put(task);
  }

  Future<void> _collectTree(Task task, List<Task> result) async {
    result.add(task);
    final children = await _isar.tasks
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
