import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/services/task_organization_manager.dart';

void main() {
  late Directory directory;
  late Isar isar;
  late TaskOrganizationManager manager;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('task_organization_');
    isar = await Isar.open(
      [TaskSchema, ChecklistColumnSchema],
      directory: directory.path,
      name: 'task_organization_${DateTime.now().microsecondsSinceEpoch}',
    );
    manager = TaskOrganizationManager(isar: isar);
  });

  tearDown(() async {
    await isar.close(deleteFromDisk: true);
    directory.deleteSync(recursive: true);
  });

  Future<Task> add(
    String name, {
    int checklistId = 41,
    int? columnId,
    int? parentId,
    int order = 0,
  }) async {
    final task = Task(
      name: name,
      checklistId: checklistId,
      columnId: columnId,
      parentTaskId: parentId,
      sortOrder: order,
    );
    await isar.writeTxn(() => isar.tasks.put(task));
    return task;
  }

  Future<ChecklistColumn> addColumn(int checklistId, String name) async {
    final column = ChecklistColumn(checklistId: checklistId, name: name);
    await isar.writeTxn(() => isar.checklistColumns.put(column));
    return column;
  }

  test('自定义排序支持同列与跨列移动且重新加载稳定', () async {
    final first = await add('一', columnId: 7, order: 0);
    final second = await add('二', columnId: 7, order: 65536);
    final other = await add('三', columnId: 8, order: 0);

    await manager.moveTopLevelTask(
      taskId: second.id,
      checklistId: 41,
      targetColumnId: 7,
      targetIndex: 0,
      sortMode: ChecklistSortMode.custom,
    );
    await manager.moveTopLevelTask(
      taskId: first.id,
      checklistId: 41,
      targetColumnId: 8,
      targetIndex: 1,
      sortMode: ChecklistSortMode.custom,
    );

    final column7 = await isar.tasks
        .where()
        .columnIdEqualTo(7)
        .sortBySortOrder()
        .findAll();
    final column8 = await isar.tasks
        .where()
        .columnIdEqualTo(8)
        .sortBySortOrder()
        .findAll();
    expect(column7.map((task) => task.id), [second.id]);
    expect(column8.map((task) => task.id), [other.id, first.id]);
  });

  test('计算排序拒绝拖动且不修改位置', () async {
    final task = await add('任务', columnId: 7, order: 123);
    await expectLater(
      manager.moveTopLevelTask(
        taskId: task.id,
        checklistId: 41,
        targetColumnId: 8,
        targetIndex: 0,
        sortMode: ChecklistSortMode.title,
      ),
      throwsStateError,
    );
    final stored = await isar.tasks.get(task.id);
    expect((stored!.columnId, stored.sortOrder), (7, 123));
  });

  test('顶层拖动不破坏子任务树且子任务不能独立跨列', () async {
    final parent = await add('父', columnId: 7);
    final child = await add('子', parentId: parent.id, order: 9);
    await manager.moveTopLevelTask(
      taskId: parent.id,
      checklistId: 41,
      targetColumnId: 8,
      targetIndex: 0,
      sortMode: ChecklistSortMode.custom,
    );
    expect((await isar.tasks.get(child.id))!.parentTaskId, parent.id);
    await expectLater(
      manager.moveTopLevelTask(
        taskId: child.id,
        checklistId: 41,
        targetColumnId: 8,
        targetIndex: 0,
        sortMode: ChecklistSortMode.custom,
      ),
      throwsStateError,
    );
  });

  test('显式移动整棵树到未分组并可整体撤销', () async {
    final parent = await add('父', checklistId: 99, columnId: 5, order: 77);
    final child = await add(
      '子',
      checklistId: 99,
      parentId: parent.id,
      order: 88,
    );
    await manager.moveTreeToChecklist(parent.id, 1234);
    var moved = await isar.tasks.getAll([parent.id, child.id]);
    expect(moved.map((task) => task!.checklistId), everyElement(1234));
    expect(moved.map((task) => task!.columnId), everyElement(isNull));
    await manager.undoLastTreeMove();
    moved = await isar.tasks.getAll([parent.id, child.id]);
    expect(
      (moved[0]!.checklistId, moved[0]!.columnId, moved[0]!.sortOrder),
      (99, 5, 77),
    );
    expect((moved[1]!.checklistId, moved[1]!.parentTaskId), (99, parent.id));
  });

  test('显式移动整棵树到目标列末尾并可整体撤销', () async {
    final column = await addColumn(1234, '进行中');
    await add('已有任务', checklistId: 1234, columnId: column.id, order: 80);
    final parent = await add('父', checklistId: 99, columnId: 5, order: 77);
    final child = await add(
      '子',
      checklistId: 99,
      parentId: parent.id,
      order: 88,
    );

    await manager.moveTreeToChecklist(
      parent.id,
      1234,
      targetColumnId: column.id,
    );

    var moved = await isar.tasks.getAll([parent.id, child.id]);
    expect(
      (moved[0]!.checklistId, moved[0]!.columnId, moved[0]!.sortOrder),
      (1234, column.id, 80 + TaskOrganizationManager.orderGap),
    );
    expect((moved[1]!.checklistId, moved[1]!.columnId), (1234, null));

    await manager.undoLastTreeMove();
    moved = await isar.tasks.getAll([parent.id, child.id]);
    expect(
      (moved[0]!.checklistId, moved[0]!.columnId, moved[0]!.sortOrder),
      (99, 5, 77),
    );
    expect((moved[1]!.checklistId, moved[1]!.parentTaskId), (99, parent.id));
  });

  test('移动整棵树时拒绝不属于目标清单的列', () async {
    final column = await addColumn(41, '其他清单的列');
    final parent = await add('父', checklistId: 99, columnId: 5, order: 77);

    await expectLater(
      manager.moveTreeToChecklist(parent.id, 1234, targetColumnId: column.id),
      throwsStateError,
    );

    final stored = await isar.tasks.get(parent.id);
    expect(
      (stored!.checklistId, stored.columnId, stored.sortOrder),
      (99, 5, 77),
    );
    expect(manager.canUndoTreeMove, isFalse);
  });

  test('事务中途失败不会留下部分树移动', () async {
    final parent = await add('父', checklistId: 9, columnId: 5, order: 77);
    final child = await add(
      '子',
      checklistId: 9,
      parentId: parent.id,
      order: 88,
    );
    final failing = TaskOrganizationManager(
      isar: isar,
      transactionProbe: () async => throw StateError('模拟失败'),
    );
    await expectLater(
      failing.moveTreeToChecklist(parent.id, 10),
      throwsStateError,
    );
    final stored = await isar.tasks.getAll([parent.id, child.id]);
    expect((stored[0]!.checklistId, stored[0]!.columnId), (9, 5));
    expect(stored[1]!.checklistId, 9);
    expect(failing.canUndoTreeMove, isFalse);
  });
}
