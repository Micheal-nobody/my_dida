import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:isar_community/isar.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/logger/logger.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/models/checklist_root_order.dart';
import 'package:my_dida/features/data_transfer/services/dida_import_service.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/models/habit_check_in_record.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_notification.dart';
import 'package:path_provider/path_provider.dart';

enum DataTransferFormat {
  myDida, // 本软件 JSON 备份
  didaCsv, // 滴答清单 CSV 备份
}

class DataTransferService {
  final Isar _isar = getIt<Isar>();

  /// 获取默认的导出路径
  Future<String> getDefaultExportPath() async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}${Platform.pathSeparator}dida_backup.json';
  }

  /// 导出数据
  /// [filePath] 导出的文件目标绝对路径
  Future<void> exportData(String filePath) async {
    try {
      final file = File(filePath);
      await file.writeAsBytes(await createExportBytes(), flush: true);
      logger.i('数据成功导出至: $filePath');
    } catch (e, stack) {
      logger.e('数据导出失败', error: e, stackTrace: stack);
      rethrow;
    }
  }

  /// 生成可交给系统文件保存器的 JSON 备份字节。
  Future<Uint8List> createExportBytes() async {
    final checklists = await _isar.checklists.where().findAll();
    final checklistFolders = await _isar.checklistFolders.where().findAll();
    final checklistColumns = await _isar.checklistColumns.where().findAll();
    final tasks = await _isar.tasks.where().findAll();
    final habits = await _isar.habits.where().findAll();
    final habitCheckInRecords = await _isar.habitCheckInRecords
        .where()
        .findAll();
    final pomodoroRecords = await _isar.pomodoroRecords.where().findAll();
    final pomodoros = await _isar.pomodoros.where().findAll();

    final taskJson = <Map<String, dynamic>>[];
    for (final task in tasks) {
      final links = await _isar.taskNotifications
          .where()
          .taskIdEqualTo(task.id)
          .findAll();
      final notifications = (await _isar.notifications.getAll(
        links.map((item) => item.notificationId).toList(),
      )).whereType<Notification>();
      taskJson.add({
        ...task.toJson(),
        'notifications': notifications
            .where((item) => item.kind != NotificationKind.snoozedTask)
            .map((item) => item.toConfigurationJson())
            .toList(),
      });
    }

    final backupData = {
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'checklists': checklists.map((e) => e.toJson()).toList(),
      'checklistFolders': checklistFolders.map((e) => e.toJson()).toList(),
      'checklistColumns': checklistColumns.map((e) => e.toJson()).toList(),
      'tasks': taskJson,
      'habits': habits.map((e) => e.toJson()).toList(),
      'habitCheckInRecords': habitCheckInRecords
          .map((e) => e.toJson())
          .toList(),
      'pomodoroRecords': pomodoroRecords.map((e) => e.toJson()).toList(),
      'pomodoros': pomodoros.map((e) => e.toJson()).toList(),
    };

    final jsonString = const JsonEncoder.withIndent('  ').convert(backupData);
    return Uint8List.fromList(utf8.encode(jsonString));
  }

  /// 导入数据
  /// [filePath] 导入文件的绝对路径
  /// [format] 导入格式，支持 JSON 与 滴答清单 CSV 备份
  Future<void> importData(
    String filePath, {
    DataTransferFormat format = DataTransferFormat.myDida,
  }) async {
    if (format == DataTransferFormat.myDida) {
      await _importMyDidaJson(filePath);
    } else {
      await importDidaCsv(filePath);
    }
  }

  Future<DidaImportReport> previewDidaCsv(String filePath) async {
    final file = File(filePath);
    if (!file.existsSync()) throw FileNotFoundException('备份文件不存在: $filePath');
    return DidaImportService(_isar).preview(await _readDidaCsv(file));
  }

  Future<DidaImportReport> importDidaCsv(String filePath) async {
    final file = File(filePath);
    if (!file.existsSync()) throw FileNotFoundException('备份文件不存在: $filePath');
    return DidaImportService(_isar).importCsv(await _readDidaCsv(file));
  }

  Future<String> _readDidaCsv(File file) async {
    final content = await file.readAsString();
    return content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  }

  Future<void> _importMyDidaJson(String filePath) async {
    try {
      final file = File(filePath);
      if (!file.existsSync()) {
        throw FileNotFoundException('备份文件不存在: $filePath');
      }

      final jsonString = await file.readAsString();
      final Map<String, dynamic> backupData =
          json.decode(jsonString) as Map<String, dynamic>;

      // 校验版本或基本格式
      if (!backupData.containsKey('version')) {
        throw const FormatException('无效的备份文件格式');
      }

      // 1. 解析各实体列表
      final checklistsJson = backupData['checklists'] as List? ?? [];
      final checklistFoldersJson =
          backupData['checklistFolders'] as List? ?? [];
      final checklistColumnsJson =
          backupData['checklistColumns'] as List? ?? [];
      final tasksJson = backupData['tasks'] as List? ?? [];
      final habitsJson = backupData['habits'] as List? ?? [];
      final habitCheckInRecordsJson =
          backupData['habitCheckInRecords'] as List? ?? [];
      final pomodoroRecordsJson = backupData['pomodoroRecords'] as List? ?? [];
      final pomodorosJson = backupData['pomodoros'] as List? ?? [];

      final checklists = checklistsJson
          .map((e) => Checklist.fromJson(e as Map<String, dynamic>))
          .toList();
      final checklistFolders = checklistFoldersJson
          .map((e) => ChecklistFolder.fromJson(e as Map<String, dynamic>))
          .toList();
      final checklistColumns = checklistColumnsJson
          .map((e) => ChecklistColumn.fromJson(e as Map<String, dynamic>))
          .toList();
      final tasks = tasksJson
          .map((e) => Task.fromJson(e as Map<String, dynamic>))
          .toList();
      final taskNotificationJson = tasksJson
          .map(
            (item) =>
                (item as Map<String, dynamic>)['notifications'] as List? ??
                const [],
          )
          .toList();
      final habits = habitsJson
          .map((e) => Habit.fromJson(e as Map<String, dynamic>))
          .toList();
      final habitCheckInRecords = habitCheckInRecordsJson
          .map((e) => HabitCheckInRecord.fromJson(e as Map<String, dynamic>))
          .toList();
      final pomodoroRecords = pomodoroRecordsJson
          .map((e) => PomodoroRecord.fromJson(e as Map<String, dynamic>))
          .toList();
      final pomodoros = pomodorosJson
          .map((e) => Pomodoro.fromJson(e as Map<String, dynamic>))
          .toList();

      // 2. 执行数据库写入事务：清空相关表并按原 ID 重新写入
      await _isar.writeTxn(() async {
        // 清空表
        await _isar.tasks.clear();
        await _isar.taskNotifications.clear();
        await _isar.notifications.clear();
        await _isar.checklistColumns.clear();
        await _isar.checklists.clear();
        await _isar.checklistFolders.clear();
        await _isar.checklistRootOrders.clear();
        await _isar.habits.clear();
        await _isar.habitCheckInRecords.clear();
        await _isar.pomodoroRecords.clear();
        await _isar.pomodoros.clear();

        // 重新写入
        await _isar.checklists.putAll(checklists);
        await _isar.checklistFolders.putAll(checklistFolders);
        await _isar.checklistColumns.putAll(checklistColumns);
        await _isar.tasks.putAll(tasks);
        for (var index = 0; index < tasks.length; index++) {
          for (final raw in taskNotificationJson[index]) {
            final notification = Notification.fromConfigurationJson(
              Map<String, dynamic>.from(raw as Map),
            )..validate();
            await _isar.notifications.put(notification);
            await _isar.taskNotifications.put(
              TaskNotification(
                taskId: tasks[index].id,
                notificationId: notification.id,
              ),
            );
          }
        }
        await _isar.habits.putAll(habits);
        await _isar.habitCheckInRecords.putAll(habitCheckInRecords);
        await _isar.pomodoroRecords.putAll(pomodoroRecords);
        await _isar.pomodoros.putAll(pomodoros);

        // 保证必须包含默认清单（收集箱）
        final defaultBox = await _isar.checklists.get(
          AppConstants.defaultCheckList.id,
        );
        if (defaultBox == null) {
          final box = Checklist(name: '收集箱', role: ChecklistRole.inbox)
            ..id = AppConstants.defaultCheckList.id;
          await _isar.checklists.put(box);
        }
      });

      logger.i('数据成功从 $filePath 导入。');
    } catch (e, stack) {
      logger.e('数据导入失败', error: e, stackTrace: stack);
      rethrow;
    }
  }

  /// 删除数据（清空所有实体类数据）
  Future<void> clearData() async {
    try {
      await _isar.writeTxn(() async {
        await _isar.tasks.clear();
        await _isar.taskNotifications.clear();
        await _isar.notifications.clear();
        await _isar.checklistColumns.clear();
        await _isar.checklists.clear();
        await _isar.checklistFolders.clear();
        await _isar.checklistRootOrders.clear();
        await _isar.habits.clear();
        await _isar.habitCheckInRecords.clear();
        await _isar.pomodoroRecords.clear();
        await _isar.pomodoros.clear();

        // 重新生成默认清单（收集箱）
        final box = Checklist(name: '收集箱', role: ChecklistRole.inbox)
          ..id = AppConstants.defaultCheckList.id;
        await _isar.checklists.put(box);
      });
    } catch (e, stack) {
      logger.e('删除数据失败', error: e, stackTrace: stack);
      rethrow;
    }
  }
}

class FileNotFoundException implements Exception {
  FileNotFoundException(this.message);

  final String message;

  @override
  String toString() => 'FileNotFoundException: $message';
}
