import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_view_preference.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/models/checklist_root_order.dart';
import 'package:my_dida/features/data_transfer/services/dida_import_service.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/task_notification.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const _header =
    'Folder Name,List Name,Title,Kind,Tags,Content,Is Check list,Start Date,Due Date,Reminder,Repeat,Priority,Status,Completed Time,Created Time,Order,Timezone,Is All Day,Is Floating,Column Name,Column Order,View Mode,taskId,parentId,projectKind\n';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// 将 CSV 中的 UTC 时间按任务时区换算为项目使用的墙上时间。
  DateTime taskWallOf(String source, String timezone) {
    final normalized = source.replaceFirstMapped(
      RegExp(r'([+-])(\d{2})(\d{2})$'),
      (m) => '${m[1]}${m[2]}:${m[3]}',
    );
    final utc = DateTime.parse(normalized).toUtc();
    final local = tz.TZDateTime.from(utc, tz.getLocation(timezone));
    return DateTime(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
    );
  }

  setUpAll(tzdata.initializeTimeZones);

  late Directory directory;
  late Isar isar;
  late DidaImportService service;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('dida_import_');
    isar = await Isar.open(
      [
        TaskSchema,
        NotificationSchema,
        TaskNotificationSchema,
        ChecklistSchema,
        ChecklistViewPreferenceSchema,
        ChecklistFolderSchema,
        ChecklistRootOrderSchema,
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

  test('文件级预检失败不修改旧数据', () async {
    await isar.writeTxn(() async {
      await isar.checklists.put(Checklist(name: '原清单'));
      await isar.tasks.put(Task(name: '原任务'));
    });
    const invalid = 'Title,Content\n错误任务,无有效表头\n';
    await expectLater(
      service.importCsv(invalid),
      throwsA(isA<DidaImportException>()),
    );
    expect((await isar.tasks.where().findAll()).single.name, '原任务');
    expect((await isar.checklists.where().findAll()).single.name, '原清单');
  });

  test('数据行错误时跳过该行并继续导入', () async {
    final csv =
        '$_header'
        'A,工作,错误任务,UNKNOWN,,,N,,,,,0,0,,,1,Asia/Shanghai,false,false,,,LIST,bad-1,,TASK\n'
        'A,工作,正常任务,TEXT,,可正常导入,N,,,,,0,0,,,2,Asia/Shanghai,false,false,,,LIST,good-1,,TASK\n';

    final report = await service.importCsv(csv);

    expect(report.hasErrors, isFalse);
    expect(report.importedTasks, 1);
    expect(report.warnings, hasLength(1));
    expect(report.warnings.single.row, 2);
    expect(report.warnings.single.message, contains('已跳过该行'));
    expect((await isar.tasks.where().findAll()).single.name, '正常任务');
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
    expect(
      (await isar.checklistViewPreferences
              .where()
              .checklistIdEqualTo(list.id)
              .findFirst())!
          .viewMode,
      ChecklistViewMode.kanban,
    );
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

  test('非全天任务的开始与截止时间相同时按时间点导入', () async {
    final csv =
        '${_header}'
        '提醒,下一个周期前做,洗澡!,CHECKLIST,,大约耗时20分钟,Y,2026-06-19T13:45:00+0000,2026-06-19T13:45:00+0000,-PT0S,,3,2,2026-06-19T14:20:24+0000,2026-04-17T11:58:40+0000,-1099514118144,Asia/Shanghai,false,false,,,list,66,,TASK\n';

    final report = await service.importCsv(csv);

    expect(report.hasErrors, isFalse);
    final task = (await isar.tasks.where().findAll()).single;
    expect(
      task.startTime,
      taskWallOf('2026-06-19T13:45:00+0000', 'Asia/Shanghai'),
    );
    expect(task.endTime, isNull);
  });

  test('仅 Start Date 按时间点导入', () async {
    final csv =
        '$_header'
        '提醒,测试,仅开始,TEXT,,,N,2026-06-19T13:45:00+0000,,,-PT0S,0,0,,2026-04-17T11:58:40+0000,0,Asia/Shanghai,false,false,,,list,67,,TASK\n';

    final report = await service.importCsv(csv);

    expect(report.hasErrors, isFalse);
    final task = (await isar.tasks.where().findAll()).single;
    expect(
      task.startTime,
      taskWallOf('2026-06-19T13:45:00+0000', 'Asia/Shanghai'),
    );
    expect(task.endTime, isNull);
  });

  test('仅 Due Date 规范化为内部时间点', () async {
    final csv =
        '$_header'
        '提醒,测试,仅截止,TEXT,,,N,,2026-06-19T13:45:00+0000,,-PT0S,0,0,,2026-04-17T11:58:40+0000,0,Asia/Shanghai,false,false,,,list,68,,TASK\n';

    final report = await service.importCsv(csv);

    expect(report.hasErrors, isFalse);
    final task = (await isar.tasks.where().findAll()).single;
    expect(
      task.startTime,
      taskWallOf('2026-06-19T13:45:00+0000', 'Asia/Shanghai'),
    );
    expect(task.endTime, isNull);
  });

  test('结束早于开始的时间段不导入', () async {
    final csv =
        '$_header'
        '提醒,测试,非法时间段,TEXT,,,N,2026-06-19T14:45:00+0000,2026-06-19T13:45:00+0000,,-PT0S,0,0,,2026-04-17T11:58:40+0000,0,Asia/Shanghai,false,false,,,list,69,,TASK\n';

    final report = await service.importCsv(csv);

    expect(report.hasErrors, isFalse);
    expect(report.importedTasks, 0);
    expect(report.warnings, hasLength(1));
    expect(report.warnings.single.message, contains('任务时间无效'));
    expect(await isar.tasks.where().findAll(), isEmpty);
  });

  test('按 CSV 中的任务时区换算排期时间', () async {
    const csv =
        '$_header'
        '工作,时区测试,纽约任务,TEXT,,,N,2026-06-19T13:45:00+0000,,,,0,0,,2026-04-17T11:58:40+0000,0,America/New_York,false,false,,,list,70,,TASK\n';

    final report = await service.importCsv(csv);

    expect(report.hasErrors, isFalse);
    final task = (await isar.tasks.where().findAll()).single;
    expect(task.startTime, DateTime(2026, 6, 19, 9, 45));
  });

  test('全天任务按任务时区落在正确日期', () async {
    const csv =
        '$_header'
        '工作,全天测试,全天任务,TEXT,,,N,2026-07-06T16:00:00+0000,2026-07-06T16:00:00+0000,,,0,0,,2026-05-05T03:46:06+0000,0,Asia/Shanghai,true,false,,,list,71,,TASK\n';

    final report = await service.importCsv(csv);

    expect(report.hasErrors, isFalse);
    final task = (await isar.tasks.where().findAll()).single;
    expect(task.isAllDay, isTrue);
    expect(task.startTime, DateTime(2026, 7, 7));
    expect(task.endTime, isNull);
  });

  test('导入包含滴答元数据行的官方 CSV', () async {
    const csv = '''"Date: 2026-07-31+0000"
"Version: 7.2"
"Status:
0 Normal
-1 Abandoned
2 Completed"
"Folder Name","List Name","Title","Kind","Tags","Content","Is Check list","Start Date","Due Date","Reminder","Repeat","Priority","Status","Created Time","Completed Time","Order","Timezone","Is All Day","Is Floating","Column Name","Column Order","View Mode","taskId","parentId","projectKind"
"提醒","活动开启提醒","17周的英语 presentation 作业","TEXT","","有点麻烦，但是得做","N","2026-06-06T16:00:00+0000","2026-06-06T16:00:00+0000","","","0","2","2026-05-12T02:37:05+0000","2026-06-07T12:12:48+0000","-458752","Asia/Shanghai","true","false",,,"list","1","","TASK"
''';

    final report = await service.importCsv(csv);

    expect(report.hasErrors, isFalse);
    expect(report.importedTasks, 1);
    final task = (await isar.tasks.where().findAll()).single;
    expect(task.name, '17周的英语 presentation 作业');
    expect(task.description, '有点麻烦，但是得做');
    expect(task.completedAt!.toUtc(), DateTime.utc(2026, 6, 7, 12, 12, 48));
    expect(task.isAllDay, isTrue);
    expect(task.startTime, DateTime(2026, 6, 7));
    expect(task.endTime, isNull);
  });

  test('真实滴答备份中的已完成项目符号解析为检查点', () async {
    final csv = await File(
      'docs/version_goal/v130/Dida-backup-2026-07-22.csv',
    ).readAsString();

    final report = await service.importCsv(csv);

    expect(report.hasErrors, isFalse);
    final task = (await isar.tasks.where().findAll()).singleWhere(
      (task) => task.name == '洗澡!',
    );
    expect(task.description, '上次耗时20分钟（收拾物品，洗，回来）');
    expect(
      task.startTime,
      taskWallOf('2025-06-10T13:05:00+0000', 'Asia/Shanghai'),
    );
    expect(task.checkpoints.map((checkpoint) => checkpoint.name), [
      '沐浴露，洗发膏，护发素',
      '上衣，裤子，内裤',
      '眼镜盒，拖鞋',
      '回来后把内裤泡起来',
    ]);
    expect(task.checkpoints.every((checkpoint) => checkpoint.isDone), isTrue);
  });

  test('检查点兼容非 LF 行分隔符', () async {
    const csv =
        '$_header'
        '生活,日常,洗澡!,CHECKLIST,,"说明\r▪ 第一项\r▪ 第二项",Y,,,,,0,0,,,1,Asia/Shanghai,false,false,,,LIST,1,,TASK\n';

    await service.importCsv(csv);

    final task = (await isar.tasks.where().findAll()).single;
    expect(task.description, '说明');
    expect(task.checkpoints.map((checkpoint) => checkpoint.name), [
      '第一项',
      '第二项',
    ]);
    expect(task.checkpoints.every((checkpoint) => checkpoint.isDone), isTrue);
  });
}
