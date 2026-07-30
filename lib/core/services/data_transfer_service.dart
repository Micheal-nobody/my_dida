import 'dart:convert';
import 'dart:io';

import 'package:isar_community/isar.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/logger/logger.dart';
import 'package:my_dida/core/services/dida_import_service.dart';
import 'package:my_dida/core/utils/dida_csv_parser.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/models/habit_check_in_record.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tomato/models/custom_tomato.dart';
import 'package:my_dida/features/tomato/models/tomato_record.dart';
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
      // 1. 获取所有需要导出的实体数据
      final checklists = await _isar.checklists.where().findAll();
      final checklistFolders = await _isar.checklistFolders.where().findAll();
      final checklistColumns = await _isar.checklistColumns.where().findAll();
      final tasks = await _isar.tasks.where().findAll();
      final habits = await _isar.habits.where().findAll();
      final habitCheckInRecords = await _isar.habitCheckInRecords
          .where()
          .findAll();
      final tomatoRecords = await _isar.tomatoRecords.where().findAll();
      final customTomatoes = await _isar.customTomatos.where().findAll();

      // 2. 组装成 JSON Map
      final backupData = {
        'version': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'checklists': checklists.map((e) => e.toJson()).toList(),
        'checklistFolders': checklistFolders.map((e) => e.toJson()).toList(),
        'checklistColumns': checklistColumns.map((e) => e.toJson()).toList(),
        'tasks': tasks.map((e) => e.toJson()).toList(),
        'habits': habits.map((e) => e.toJson()).toList(),
        'habitCheckInRecords': habitCheckInRecords
            .map((e) => e.toJson())
            .toList(),
        'tomatoRecords': tomatoRecords.map((e) => e.toJson()).toList(),
        'customTomatoes': customTomatoes.map((e) => e.toJson()).toList(),
      };

      // 3. 写入文件
      final file = File(filePath);
      final jsonString = const JsonEncoder.withIndent('  ').convert(backupData);
      await file.writeAsString(jsonString, flush: true);
      logger.i('数据成功导出至: $filePath');
    } catch (e, stack) {
      logger.e('数据导出失败', error: e, stackTrace: stack);
      rethrow;
    }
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
    if (!await file.exists()) throw FileNotFoundException('备份文件不存在: $filePath');
    return DidaImportService(_isar).preview(await file.readAsString());
  }

  Future<DidaImportReport> importDidaCsv(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) throw FileNotFoundException('备份文件不存在: $filePath');
    return DidaImportService(_isar).importCsv(await file.readAsString());
  }

  Future<void> _importMyDidaJson(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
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
      final tomatoRecordsJson = backupData['tomatoRecords'] as List? ?? [];
      final customTomatoesJson = backupData['customTomatoes'] as List? ?? [];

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
      final habits = habitsJson
          .map((e) => Habit.fromJson(e as Map<String, dynamic>))
          .toList();
      final habitCheckInRecords = habitCheckInRecordsJson
          .map((e) => HabitCheckInRecord.fromJson(e as Map<String, dynamic>))
          .toList();
      final tomatoRecords = tomatoRecordsJson
          .map((e) => TomatoRecord.fromJson(e as Map<String, dynamic>))
          .toList();
      final customTomatoes = customTomatoesJson
          .map((e) => CustomTomato.fromJson(e as Map<String, dynamic>))
          .toList();

      // 2. 执行数据库写入事务：清空相关表并按原 ID 重新写入
      await _isar.writeTxn(() async {
        // 清空表
        await _isar.tasks.clear();
        await _isar.checklistColumns.clear();
        await _isar.checklists.clear();
        await _isar.checklistFolders.clear();
        await _isar.habits.clear();
        await _isar.habitCheckInRecords.clear();
        await _isar.tomatoRecords.clear();
        await _isar.customTomatos.clear();

        // 重新写入
        await _isar.checklists.putAll(checklists);
        await _isar.checklistFolders.putAll(checklistFolders);
        await _isar.checklistColumns.putAll(checklistColumns);
        await _isar.tasks.putAll(tasks);
        await _isar.habits.putAll(habits);
        await _isar.habitCheckInRecords.putAll(habitCheckInRecords);
        await _isar.tomatoRecords.putAll(tomatoRecords);
        await _isar.customTomatos.putAll(customTomatoes);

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

  // 保留旧导入实现供开发期数据对照，对外入口已切换为预检导入器。
  // ignore: unused_element
  Future<void> _importDidaCsv(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        throw FileNotFoundException('备份文件不存在: $filePath');
      }

      final csvText = await file.readAsString();
      final csvRows = DidaCsvParser.parseCsv(csvText);
      if (csvRows.isEmpty) {
        throw const FormatException('备份文件为空或格式不正确');
      }

      final header = csvRows.first;
      final int listNameIdx = header.indexOf('List Name');
      final int titleIdx = header.indexOf('Title');
      final int tagsIdx = header.indexOf('Tags');
      final int contentIdx = header.indexOf('Content');
      final int isChecklistIdx = header.indexOf('Is Check list');
      final int startDateIdx = header.indexOf('Start Date');
      final int dueDateIdx = header.indexOf('Due Date');
      final int priorityIdx = header.indexOf('Priority');
      final int statusIdx = header.indexOf('Status');
      final int isAllDayIdx = header.indexOf('Is All Day');
      final int taskIdIdx = header.indexOf('taskId');
      final int parentIdIdx = header.indexOf('parentId');

      if (titleIdx == -1 || contentIdx == -1) {
        throw const FormatException('CSV文件缺少关键列（Title或Content）');
      }

      // 清除所有已有的核心实体数据（遵循用户的首选方案：清空所有数据）
      await _isar.writeTxn(() async {
        await _isar.tasks.clear();
        await _isar.checklistColumns.clear();
        await _isar.checklists.clear();
        await _isar.checklistFolders.clear();
        await _isar.habits.clear();
        await _isar.habitCheckInRecords.clear();
        await _isar.tomatoRecords.clear();
        await _isar.customTomatos.clear();

        // 重新生成默认清单（收集箱）
        final box = Checklist(name: '收集箱', role: ChecklistRole.inbox)
          ..id = AppConstants.defaultCheckList.id;
        await _isar.checklists.put(box);
      });

      final Map<String, int> checklistNameToIdMap = {
        'Inbox': AppConstants.defaultCheckList.id,
        '': AppConstants.defaultCheckList.id,
      };
      final Map<String, int> didaTaskIdToLocalId = {};
      final List<Map<String, dynamic>> subTaskRelations = [];

      await _isar.writeTxn(() async {
        for (int i = 1; i < csvRows.length; i++) {
          final row = csvRows[i];
          if (row.length <= titleIdx) continue;

          final listName = listNameIdx != -1 && listNameIdx < row.length
              ? row[listNameIdx]
              : '';
          final title = titleIdx < row.length ? row[titleIdx] : '';
          final tagsStr = tagsIdx != -1 && tagsIdx < row.length
              ? row[tagsIdx]
              : '';
          final content = contentIdx < row.length ? row[contentIdx] : '';
          final isChecklistStr =
              isChecklistIdx != -1 && isChecklistIdx < row.length
              ? row[isChecklistIdx]
              : '';
          final startDateStr = startDateIdx != -1 && startDateIdx < row.length
              ? row[startDateIdx]
              : '';
          final dueDateStr = dueDateIdx != -1 && dueDateIdx < row.length
              ? row[dueDateIdx]
              : '';
          final priorityStr = priorityIdx != -1 && priorityIdx < row.length
              ? row[priorityIdx]
              : '';
          final statusStr = statusIdx != -1 && statusIdx < row.length
              ? row[statusIdx]
              : '';
          final isAllDayStr = isAllDayIdx != -1 && isAllDayIdx < row.length
              ? row[isAllDayIdx]
              : '';
          final didaTaskId = taskIdIdx != -1 && taskIdIdx < row.length
              ? row[taskIdIdx]
              : '';
          final didaParentId = parentIdIdx != -1 && parentIdIdx < row.length
              ? row[parentIdIdx]
              : '';

          if (title.isEmpty && content.isEmpty && didaTaskId.isEmpty) continue;

          // 1. 确定清单ID
          int localChecklistId = AppConstants.defaultCheckList.id;
          if (listName.isNotEmpty && listName.toLowerCase() != 'inbox') {
            if (checklistNameToIdMap.containsKey(listName)) {
              localChecklistId = checklistNameToIdMap[listName]!;
            } else {
              final newList = Checklist(name: listName);
              await _isar.checklists.put(newList);
              checklistNameToIdMap[listName] = newList.id;
              localChecklistId = newList.id;
            }
          }

          // 2. 解析时间
          final startTime = DidaCsvParser.parseDateTime(startDateStr);
          final endTime = DidaCsvParser.parseDateTime(dueDateStr);
          final isAllDay = isAllDayStr.toLowerCase() == 'true';

          // 3. 解析完成状态 (2代表已完成)
          final isDone = statusStr == '2';

          // 4. 解析优先级
          final priority = TaskPriority
              .values[DidaCsvParser.parsePriorityIndex(priorityStr)];

          // 5. 解析标签
          final tags = DidaCsvParser.parseTags(tagsStr);

          // 6. 解析子项
          final List<CheckPoint> checkpoints = [];
          String description = content;
          final isChecklist = isChecklistStr.toUpperCase() == 'Y';

          if (isChecklist) {
            final lines = content.split('\n');
            final List<String> descriptionLines = [];
            for (final line in lines) {
              final trimmedLine = line.trim();
              if (trimmedLine.startsWith('▪')) {
                String cpText = trimmedLine.substring(1).trim();
                bool cpDone = false;
                if (cpText.startsWith('[x]') || cpText.startsWith('[X]')) {
                  cpDone = true;
                  cpText = cpText.substring(3).trim();
                } else if (cpText.startsWith('[ ]')) {
                  cpDone = false;
                  cpText = cpText.substring(3).trim();
                } else {
                  // 没有明确前缀，跟随主任务状态（遵循用户的首选方案：跟随主任务状态）
                  cpDone = isDone;
                }
                checkpoints.add(CheckPoint(name: cpText, isDone: cpDone));
              } else {
                descriptionLines.add(line);
              }
            }
            description = descriptionLines.join('\n').trim();
          }

          // 7. 构建并保存 Task
          final task = Task(
            name: title.isEmpty ? '无标题' : title,
            isAllDay: isAllDay,
            description: description,
            isDone: isDone,
            checkpoints: checkpoints,
            startTime: startTime,
            endTime: endTime,
            checklistId: localChecklistId,
            priority: priority,
            tags: tags,
          );

          await _isar.tasks.put(task);

          if (didaTaskId.isNotEmpty) {
            didaTaskIdToLocalId[didaTaskId] = task.id;
          }

          if (didaParentId.isNotEmpty) {
            subTaskRelations.add({
              'childLocalId': task.id,
              'didaParentId': didaParentId,
            });
          }
        }

        // 第二阶段：更新父子任务级联关系（遵循用户的首选方案：恢复父子关系）
        final Map<int, List<int>> parentToChildrenLocalIds = {};
        final List<Task> tasksToUpdate = [];

        for (final rel in subTaskRelations) {
          final int childLocalId = rel['childLocalId'] as int;
          final String didaParentId = rel['didaParentId'] as String;
          final int? parentLocalId = didaTaskIdToLocalId[didaParentId];

          if (parentLocalId != null) {
            parentToChildrenLocalIds
                .putIfAbsent(parentLocalId, () => [])
                .add(childLocalId);

            final childTask = await _isar.tasks.get(childLocalId);
            if (childTask != null) {
              final updatedChild = childTask.copyWith(
                parentTaskId: parentLocalId,
              );
              tasksToUpdate.add(updatedChild);
            }
          }
        }

        for (final entry in parentToChildrenLocalIds.entries) {
          final int parentLocalId = entry.key;
          final List<int> childrenLocalIds = entry.value;

          final parentTask = await _isar.tasks.get(parentLocalId);
          if (parentTask != null) {
            final updatedParent = parentTask.copyWith(
              subTaskIds: childrenLocalIds,
            );
            tasksToUpdate.add(updatedParent);
          }
        }

        if (tasksToUpdate.isNotEmpty) {
          await _isar.tasks.putAll(tasksToUpdate);
        }
      });

      logger.i('数据成功从滴答清单 CSV 格式导入，文件: $filePath');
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
        await _isar.checklistColumns.clear();
        await _isar.checklists.clear();
        await _isar.checklistFolders.clear();
        await _isar.habits.clear();
        await _isar.habitCheckInRecords.clear();
        await _isar.tomatoRecords.clear();
        await _isar.customTomatos.clear();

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
