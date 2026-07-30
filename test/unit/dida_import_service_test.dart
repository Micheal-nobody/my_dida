import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/features/data_transfer/services/dida_import_service.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/tasks/models/task.dart';

const _header =
    'Folder Name,List Name,Title,Kind,Tags,Content,Is Check list,Start Date,Due Date,Reminder,Repeat,Priority,Status,Completed Time,Created Time,Order,Timezone,Is All Day,Is Floating,Column Name,Column Order,View Mode,taskId,parentId,projectKind\n';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late Isar isar;
  late DidaImportService service;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('dida_import_');
    isar = await Isar.open(
      [
        TaskSchema,
        ChecklistSchema,
        ChecklistFolderSchema,
        ChecklistColumnSchema,
      ],
      directory: directory.path,
      name: 'dida_${DateTime.now().microsecondsSinceEpoch}',
    );
    service = DidaImportService(isar);
  });

  tearDown(() async {
    await isar.close(deleteFromDisk: true);
    directory.deleteSync(recursive: true);
  });

  test('预检失败不修改旧数据', () async {
    await isar.writeTxn(() async {
      await isar.checklists.put(Checklist(name: '原清单'));
      await isar.tasks.put(Task(name: '原任务', isAllDay: false));
    });
    final invalid =
        '${_header}A,工作,错误,UNKNOWN,,,N,,,,,0,0,,,1,Asia/Shanghai,false,false,,,LIST,id-1,,TASK\n';
    await expectLater(
      service.importCsv(invalid),
      throwsA(isA<DidaImportException>()),
    );
    expect((await isar.tasks.where().findAll()).single.name, '原任务');
    expect((await isar.checklists.where().findAll()).single.name, '原清单');
  });

  test('全量导入恢复文件夹、看板列、顺序和父子关系', () async {
    final csv =
        '${_header}'
        '项目,工作,子任务,TEXT,,,N,,,,,1,0,,2026-07-01T00:00:00Z,20,Asia/Shanghai,false,false,待办,20,KANBAN,child,parent,TASK\n'
        '项目,工作,父任务,CHECKLIST,,"▫ 未完成\n▪ 已完成",Y,,,,,5,2,2026-07-02T00:00:00Z,2026-07-01T00:00:00Z,10,Asia/Shanghai,false,false,进行中,10,KANBAN,parent,,TASK\n';
    final report = await service.importCsv(csv);
    expect(report.hasErrors, isFalse);
    expect(await isar.checklistFolders.count(), 1);
    final list = (await isar.checklists.where().findAll()).firstWhere(
      (c) => c.role == ChecklistRole.normal,
    );
    expect(list.viewMode, ChecklistViewMode.kanban);
    final columns = await isar.checklistColumns
        .where()
        .sortBySortOrder()
        .findAll();
    expect(columns.map((c) => c.name), ['进行中', '待办']);
    final tasks = await isar.tasks.where().sortBySortOrder().findAll();
    final parent = tasks.firstWhere((t) => t.name == '父任务');
    final child = tasks.firstWhere((t) => t.name == '子任务');
    expect(parent.checkpoints.length, 2);
    expect(child.parentTaskId, parent.id);
    expect(child.columnId, isNull);
    expect(parent.sortOrder, lessThan(child.sortOrder));
  });

  test('非全天任务的开始与截止时间相同时按单时间导入', () async {
    final csv =
        '${_header}'
        '提醒,下一个周期前做,洗澡!,CHECKLIST,,大约耗时20分钟,Y,2026-06-19T13:45:00+0000,2026-06-19T13:45:00+0000,-PT0S,,3,2,2026-06-19T14:20:24+0000,2026-04-17T11:58:40+0000,-1099514118144,Asia/Shanghai,false,false,,,list,66,,TASK\n';

    final report = await service.importCsv(csv);

    expect(report.hasErrors, isFalse);
    final task = (await isar.tasks.where().findAll()).single;
    expect(task.startTime, DateTime.utc(2026, 6, 19, 13, 45));
    expect(task.endTime, isNull);
  });
}
