import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/checklist/services/checklist_column_membership_port.dart';
import 'package:my_dida/features/tasks/models/task.dart';

/// tasks 模块提供的看板列成员持久化适配器。
class IsarChecklistColumnMembershipAdapter
    implements ChecklistColumnMembershipPort {
  IsarChecklistColumnMembershipAdapter({Isar? isar})
    : _isar = isar ?? getIt<Isar>();

  static const int _orderGap = 65536;
  final Isar _isar;

  @override
  Future<ChecklistColumnMembershipSnapshot> captureForColumnDeletion(
    int checklistId,
    int columnId,
  ) async {
    final tasks = await _isar.tasks
        .where()
        .columnIdEqualTo(columnId)
        .sortBySortOrder()
        .findAll();
    final ungrouped = await _isar.tasks
        .where()
        .filter()
        .checklistIdEqualTo(checklistId)
        .and()
        .columnIdIsNull()
        .and()
        .parentTaskIdIsNull()
        .findAll();
    final start = ungrouped.isEmpty
        ? 0
        : ungrouped
                  .map((item) => item.sortOrder)
                  .reduce((a, b) => a > b ? a : b) +
              _orderGap;
    return _TaskColumnMembershipSnapshot(tasks, start);
  }

  @override
  Future<void> moveToUngrouped(
    ChecklistColumnMembershipSnapshot snapshot,
  ) async {
    final state = snapshot as _TaskColumnMembershipSnapshot;
    for (var index = 0; index < state.tasks.length; index++) {
      state.tasks[index]
        ..columnId = null
        ..sortOrder = state.ungroupedStart + index * _orderGap;
    }
    await _isar.tasks.putAll(state.tasks);
  }

  @override
  Future<void> restore(ChecklistColumnMembershipSnapshot snapshot) async {
    final state = snapshot as _TaskColumnMembershipSnapshot;
    for (final task in state.tasks) {
      final original = state.original[task.id]!;
      task
        ..columnId = original.$1
        ..sortOrder = original.$2;
    }
    await _isar.tasks.putAll(state.tasks);
  }
}

class _TaskColumnMembershipSnapshot
    implements ChecklistColumnMembershipSnapshot {
  _TaskColumnMembershipSnapshot(this.tasks, this.ungroupedStart)
    : original = {
        for (final task in tasks) task.id: (task.columnId, task.sortOrder),
      };

  final List<Task> tasks;
  final int ungroupedStart;
  final Map<int, (int?, int)> original;
}
