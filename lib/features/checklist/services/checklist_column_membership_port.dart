/// 删除看板列时，checklist 模块与 tasks 模块之间的协作 seam。
///
/// 快照的实现细节归 tasks 模块所有；变更方法由组织管理模块在同一个 Isar
/// 写事务内调用，以保证列删除与任务归属调整能够整体提交或回滚。
abstract interface class ChecklistColumnMembershipPort {
  Future<ChecklistColumnMembershipSnapshot> captureForColumnDeletion(
    int checklistId,
    int columnId,
  );

  Future<void> moveToUngrouped(ChecklistColumnMembershipSnapshot snapshot);

  Future<void> restore(ChecklistColumnMembershipSnapshot snapshot);
}

abstract interface class ChecklistColumnMembershipSnapshot {}
