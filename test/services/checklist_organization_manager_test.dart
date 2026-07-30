import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/checklist/services/checklist_column_membership_port.dart';
import 'package:my_dida/features/checklist/services/checklist_organization_manager.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/services/isar_checklist_column_membership_adapter.dart';

void main() {
  late Directory tempDir;
  late Isar isar;
  late ChecklistOrganizationManager manager;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('organization_test_');
    isar = await Isar.open(
      [
        ChecklistSchema,
        ChecklistFolderSchema,
        ChecklistColumnSchema,
        TaskSchema,
      ],
      directory: tempDir.path,
      name: 'organization_${DateTime.now().microsecondsSinceEpoch}',
    );
    manager = ChecklistOrganizationManager(
      isar: isar,
      columnMembershipPort: IsarChecklistColumnMembershipAdapter(isar: isar),
    );
  });

  tearDown(() async {
    await isar.close(deleteFromDisk: true);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('文件夹名称标准化判重并持久化折叠状态', () async {
    final folder = await manager.createFolder('  工作  ');
    expect(folder.name, '工作');
    await expectLater(manager.createFolder('工作'), throwsA(isA<Exception>()));

    await manager.setFolderCollapsed(folder.id, true);
    expect((await isar.checklistFolders.get(folder.id))!.isCollapsed, isTrue);
    await manager.undoLastChange();
    expect((await isar.checklistFolders.get(folder.id))!.isCollapsed, isFalse);
  });

  test('删除文件夹把成员按相对顺序追加到根级且整体撤销', () async {
    final folder = await manager.createFolder('工作');
    final root = Checklist(
      name: '根级',
      sortOrder: 3 * ChecklistOrganizationManager.orderGap,
    );
    final first = Checklist(
      name: '项目甲',
      folderId: folder.id,
      sortOrder: ChecklistOrganizationManager.orderGap,
    );
    final second = Checklist(
      name: '项目乙',
      folderId: folder.id,
      sortOrder: 2 * ChecklistOrganizationManager.orderGap,
    );
    await isar.writeTxn(() => isar.checklists.putAll([root, first, second]));

    await manager.deleteFolder(folder.id);
    final moved = await manager.getChecklists(folderId: null);
    expect(moved.map((item) => item.name), ['根级', '项目甲', '项目乙']);
    expect(await isar.checklistFolders.get(folder.id), isNull);

    await manager.undoLastChange();
    expect(await isar.checklistFolders.get(folder.id), isNotNull);
    final restored = await manager.getChecklists(folderId: folder.id);
    expect(restored.map((item) => item.name), ['项目甲', '项目乙']);
  });

  test('收集箱不能移动到文件夹', () async {
    final folder = await manager.createFolder('工作');
    final inbox = Checklist(name: '收集箱', role: ChecklistRole.inbox);
    await isar.writeTxn(() => isar.checklists.put(inbox));
    await expectLater(
      manager.moveChecklist(inbox.id, folder.id),
      throwsA(isA<Exception>()),
    );
  });

  test('根级普通清单排序不包含收集箱', () async {
    final inbox = Checklist(name: '收集箱', role: ChecklistRole.inbox);
    final first = Checklist(name: '甲');
    final second = Checklist(
      name: '乙',
      sortOrder: ChecklistOrganizationManager.orderGap,
    );
    await isar.writeTxn(() => isar.checklists.putAll([inbox, first, second]));

    await manager.reorderChecklists(null, [second.id, first.id]);
    final reordered = (await manager.getChecklists(
      folderId: null,
    )).where((item) => item.role != ChecklistRole.inbox).toList();
    expect(reordered.map((item) => item.name), ['乙', '甲']);
    expect((await isar.checklists.get(inbox.id))!.sortOrder, 0);
  });

  test('Provider 按收集箱、根级和有序文件夹稳定组织物理清单', () {
    final firstFolder = ChecklistFolder(name: '甲', sortOrder: 0)..id = 10;
    final secondFolder = ChecklistFolder(name: '乙', sortOrder: 65536)..id = 20;
    final ordered = ChecklistProvider.orderPhysicalChecklists(
      [
        Checklist(name: '乙内', folderId: 20),
        Checklist(name: '根二', sortOrder: 65536),
        Checklist(name: '甲内', folderId: 10),
        Checklist(name: '根一'),
        Checklist(name: '收集箱', role: ChecklistRole.inbox),
      ],
      [firstFolder, secondFolder],
    );
    expect(ordered.map((item) => item.name), ['收集箱', '根一', '根二', '甲内', '乙内']);
    final inboxVo = ChecklistVO(
      id: 42,
      name: '自定义显示名',
      role: ChecklistRole.inbox,
    );
    expect(inboxVo.isInbox, isTrue);
    expect(const ChecklistVO(id: 1, name: '普通清单').isInbox, isFalse);
  });

  test('删除列把任务追加到未分组末尾且整体撤销', () async {
    final checklist = Checklist(name: '项目');
    await isar.writeTxn(() => isar.checklists.put(checklist));
    final column = await manager.createColumn(checklist.id, '进行中');
    final ungrouped = Task(
      name: '原未分组',
      checklistId: checklist.id,
      sortOrder: 5 * ChecklistOrganizationManager.orderGap,
    );
    final first = Task(
      name: '列任务甲',
      checklistId: checklist.id,
      columnId: column.id,
      sortOrder: ChecklistOrganizationManager.orderGap,
    );
    final second = Task(
      name: '列任务乙',
      checklistId: checklist.id,
      columnId: column.id,
      sortOrder: 2 * ChecklistOrganizationManager.orderGap,
    );
    await isar.writeTxn(() => isar.tasks.putAll([ungrouped, first, second]));

    await manager.deleteColumn(column.id);
    final tasks = await isar.tasks.where().findAll();
    tasks.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    expect(tasks.map((item) => item.name), ['原未分组', '列任务甲', '列任务乙']);
    expect(tasks.every((item) => item.columnId == null), isTrue);

    await manager.undoLastChange();
    expect(await isar.checklistColumns.get(column.id), isNotNull);
    expect((await isar.tasks.get(first.id))!.columnId, column.id);
    expect((await isar.tasks.get(second.id))!.columnId, column.id);
  });

  test('视图和排序设置按物理清单分别持久化并可撤销', () async {
    final first = Checklist(name: '甲');
    final second = Checklist(name: '乙');
    await isar.writeTxn(() => isar.checklists.putAll([first, second]));

    await manager.updateChecklistSettings(
      first.id,
      viewMode: ChecklistViewMode.kanban,
      sortMode: ChecklistSortMode.priority,
    );
    expect(
      (await isar.checklists.get(first.id))!.viewMode,
      ChecklistViewMode.kanban,
    );
    expect(
      (await isar.checklists.get(first.id))!.sortMode,
      ChecklistSortMode.priority,
    );
    expect(
      (await isar.checklists.get(second.id))!.viewMode,
      ChecklistViewMode.list,
    );

    await manager.undoLastChange();
    expect(
      (await isar.checklists.get(first.id))!.viewMode,
      ChecklistViewMode.list,
    );
    expect(
      (await isar.checklists.get(first.id))!.sortMode,
      ChecklistSortMode.custom,
    );
  });

  test('收集箱允许保存视图、排序设置并管理看板列', () async {
    final inbox = Checklist(name: '收集箱', role: ChecklistRole.inbox);
    await isar.writeTxn(() => isar.checklists.put(inbox));

    await manager.updateChecklistSettings(
      inbox.id,
      viewMode: ChecklistViewMode.kanban,
      sortMode: ChecklistSortMode.title,
    );
    final column = await manager.createColumn(inbox.id, '稍后处理');

    final reloaded = await isar.checklists.get(inbox.id);
    expect(reloaded!.viewMode, ChecklistViewMode.kanban);
    expect(reloaded.sortMode, ChecklistSortMode.title);
    expect(column.checklistId, inbox.id);
  });

  test('列排序使用稀疏顺序并拒绝遗漏成员', () async {
    final checklist = Checklist(name: '项目');
    await isar.writeTxn(() => isar.checklists.put(checklist));
    final first = await manager.createColumn(checklist.id, '待办');
    final second = await manager.createColumn(checklist.id, '完成');

    await manager.reorderColumns(checklist.id, [second.id, first.id]);
    final columns = await manager.getColumns(checklist.id);
    expect(columns.map((item) => item.name), ['完成', '待办']);
    expect(
      columns[1].sortOrder - columns[0].sortOrder,
      ChecklistOrganizationManager.orderGap,
    );
    await expectLater(
      manager.reorderColumns(checklist.id, [first.id]),
      throwsA(isA<Exception>()),
    );
  });

  test('列删除通过 tasks 端口迁移成员并在撤销时恢复', () async {
    final checklist = Checklist(name: '端口测试');
    await isar.writeTxn(() => isar.checklists.put(checklist));
    final fake = _FakeColumnMembershipPort();
    final isolatedManager = ChecklistOrganizationManager(
      isar: isar,
      columnMembershipPort: fake,
    );
    final column = await isolatedManager.createColumn(checklist.id, '列');

    await isolatedManager.deleteColumn(column.id);
    expect(fake.moveCount, 1);
    expect(await isar.checklistColumns.get(column.id), isNull);
    await isolatedManager.undoLastChange();
    expect(fake.restoreCount, 1);
    expect(await isar.checklistColumns.get(column.id), isNotNull);
  });
}

class _FakeColumnMembershipPort implements ChecklistColumnMembershipPort {
  int moveCount = 0;
  int restoreCount = 0;

  @override
  Future<ChecklistColumnMembershipSnapshot> captureForColumnDeletion(
    int checklistId,
    int columnId,
  ) async => _FakeColumnMembershipSnapshot();

  @override
  Future<void> moveToUngrouped(
    ChecklistColumnMembershipSnapshot snapshot,
  ) async {
    moveCount++;
  }

  @override
  Future<void> restore(ChecklistColumnMembershipSnapshot snapshot) async {
    restoreCount++;
  }
}

class _FakeColumnMembershipSnapshot
    implements ChecklistColumnMembershipSnapshot {}
