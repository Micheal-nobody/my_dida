import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_view_preference.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_view_preference_repository.dart';
import 'package:my_dida/features/tasks/services/active_reminder_manager.dart';
import 'package:my_dida/features/tasks/services/attachment_service.dart';
import 'package:my_dida/features/tasks/services/task_command_service.dart';
import 'package:my_dida/features/tasks/services/task_organization_manager.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_manager.dart';

import 'noop_task_reminder_scheduler.dart';

class TaskTestHarness {
  TaskTestHarness._(this.isar, this.tempDir);

  final Isar isar;
  final Directory tempDir;

  TaskRepository get taskRepository => getIt<TaskRepository>();

  TaskReminderSchedulerPort get taskReminderScheduler =>
      getIt<TaskReminderSchedulerPort>();

  /// 创建一个可直接运行的 TaskProvider
  TaskProvider createProvider({
    int checklistId = 1,
    String checklistName = '收集箱',
    ChecklistRole role = ChecklistRole.normal,
    ChecklistViewMode viewMode = ChecklistViewMode.list,
    ChecklistSortMode sortMode = ChecklistSortMode.custom,
  }) => TaskProvider(
    taskRepository: getIt<TaskRepository>(),
    taskCommands: getIt<TaskCommandService>(),
    taskOrganizationManager: getIt<TaskOrganizationManager>(),
    viewPreferenceRepository: getIt<TaskViewPreferenceRepository>(),
    taskCalendarProjectionService: getIt<TaskCalendarProjectionService>(),
    currentChecklist: ChecklistVO(
      id: checklistId,
      name: checklistName,
      role: role,
      viewMode: viewMode,
      sortMode: sortMode,
    ),
  );

  static Future<TaskTestHarness> create({
    TaskReminderSchedulerPort? taskReminderScheduler,
    Future<String> Function()? defaultTaskTimezone,
    Future<bool> Function()? useFloatingTaskTime,
  }) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await getIt.reset();

    final tempDir = await Directory.systemTemp.createTemp('my_dida_task_test_');
    final isar = await Isar.open(
      [
        TaskSchema,
        TaskViewPreferenceSchema,
        HabitSchema,
        ChecklistSchema,
        SidebarConfigSchema,
      ],
      directory: tempDir.path,
      name: 'task_test_${DateTime.now().microsecondsSinceEpoch}',
    );

    getIt
      ..registerSingleton<Isar>(isar)
      ..registerSingleton<AttachmentService>(
        AttachmentServiceImpl(documentsDirectoryProvider: () async => tempDir),
      )
      ..registerSingleton<TaskRepository>(TaskRepository())
      ..registerSingleton<ChecklistRepository>(ChecklistRepository())
      ..registerSingleton<TaskReminderSchedulerPort>(
        taskReminderScheduler ?? NoopTaskReminderScheduler(),
      )
      ..registerSingleton<TaskReminderService>(
        TaskReminderService(scheduler: getIt<TaskReminderSchedulerPort>()),
      )
      ..registerSingleton<TaskScheduleManager>(
        TaskScheduleManager(
          taskRepository: getIt<TaskRepository>(),
          taskReminderService: getIt<TaskReminderService>(),
        ),
      )
      ..registerSingleton<ActiveReminderManager>(
        ActiveReminderManager(
          taskRepository: getIt<TaskRepository>(),
          taskReminderService: getIt<TaskReminderService>(),
        ),
      )
      ..registerSingleton<TaskCalendarProjectionService>(
        TaskCalendarProjectionService(repository: getIt<TaskRepository>()),
      )
      ..registerSingleton<TaskCommandService>(
        TaskCommandService(
          taskRepository: getIt<TaskRepository>(),
          taskReminderService: getIt<TaskReminderService>(),
          taskScheduleManager: getIt<TaskScheduleManager>(),
          defaultTaskTimezone:
              defaultTaskTimezone ?? (() async => 'Asia/Shanghai'),
          useFloatingTaskTime: useFloatingTaskTime,
          checklistExists: (checklistId) async =>
              await getIt<ChecklistRepository>().selectById(checklistId) !=
              null,
          attachmentService: getIt<AttachmentService>(),
        ),
      )
      ..registerSingleton<TaskOrganizationManager>(
        TaskOrganizationManager(isar: isar),
      )
      ..registerSingleton<TaskViewPreferenceRepository>(
        TaskViewPreferenceRepository(isar: isar),
      );

    return TaskTestHarness._(isar, tempDir);
  }

  Future<void> dispose() async {
    await getIt.reset();
    await isar.close(deleteFromDisk: true);
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  }
}
