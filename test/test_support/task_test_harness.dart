import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/models/checklist_view_preference.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/checklist/repositories/checklist_view_preference_repository.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/task_notification.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/services/active_reminder_manager.dart';
import 'package:my_dida/features/tasks/services/attachment_service.dart';
import 'package:my_dida/features/tasks/services/task_batch_service.dart';
import 'package:my_dida/features/tasks/services/task_classification_service.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/services/task_content_service.dart';
import 'package:my_dida/features/tasks/services/task_creation_service.dart';
import 'package:my_dida/features/tasks/services/task_grouping_service.dart';
import 'package:my_dida/features/tasks/services/task_organization_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_service.dart';
import 'package:my_dida/features/tasks/services/task_trash_service.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_manager.dart';

import 'noop_task_reminder_scheduler.dart';

class TaskTestHarness {
  TaskTestHarness._(this.isar, this.tempDir);

  final Isar isar;
  final Directory tempDir;

  TaskRepository get taskRepository => getIt<TaskRepository>();

  NotificationRepository get notificationRepository =>
      getIt<NotificationRepository>();

  ChecklistRepository get checklistRepository => getIt<ChecklistRepository>();

  ChecklistViewPreferenceRepository get viewPreferenceRepository =>
      getIt<ChecklistViewPreferenceRepository>();

  TaskCreationService get creationService => getIt<TaskCreationService>();

  TaskTrashService get trashService => getIt<TaskTrashService>();

  TaskScheduleService get scheduleService => getIt<TaskScheduleService>();

  TaskCompletionService get completionService => getIt<TaskCompletionService>();

  TaskContentService get contentService => getIt<TaskContentService>();

  TaskBatchService get batchService => getIt<TaskBatchService>();

  TaskCapabilityTestDriver get taskCommands => TaskCapabilityTestDriver(this);

  Future<Task> createTask(Task draft) async {
    final result = await creationService.create(draft);
    return (await taskRepository.selectById(result.primaryTaskId!))!;
  }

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
    viewPreferenceRepository: getIt<ChecklistViewPreferenceRepository>(),
    taskCalendarProjectionService: getIt<TaskCalendarProjectionService>(),
  );

  TaskPageProvider createPageProvider({
    int checklistId = 1,
    String checklistName = '收集箱',
    ChecklistRole role = ChecklistRole.normal,
    ChecklistViewMode viewMode = ChecklistViewMode.list,
    ChecklistSortMode sortMode = ChecklistSortMode.custom,
    List<ChecklistRef>? allChecklists,
  }) {
    final currentChecklist = ChecklistRef(
      id: checklistId,
      name: checklistName,
      role: role,
    );
    return TaskPageProvider(
      taskRepository: getIt<TaskRepository>(),
      viewPreferenceRepository: getIt<ChecklistViewPreferenceRepository>(),
      groupingService: getIt<TaskGroupingService>(),
      trashService: getIt<TaskTrashService>(),
      currentChecklist: currentChecklist,
      allChecklists: allChecklists ?? [currentChecklist],
    );
  }

  static Future<TaskTestHarness> create({
    TaskReminderSchedulerPort? taskReminderScheduler,
    Duration reminderRetryDelay = const Duration(seconds: 30),
  }) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await getIt.reset();

    final tempDir = await Directory.systemTemp.createTemp('my_dida_task_test_');
    final isar = await Isar.open(
      [
        TaskSchema,
        NotificationSchema,
        TaskNotificationSchema,
        ChecklistViewPreferenceSchema,
        HabitSchema,
        ChecklistSchema,
        ChecklistColumnSchema,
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
      ..registerSingleton<NotificationRepository>(
        NotificationRepository(isar: isar),
      )
      ..registerSingleton<ChecklistRepository>(ChecklistRepository())
      ..registerSingleton<TaskReminderSchedulerPort>(
        taskReminderScheduler ?? NoopTaskReminderScheduler(),
      )
      ..registerSingleton<TaskReminderService>(
        TaskReminderService(scheduler: getIt<TaskReminderSchedulerPort>()),
      )
      ..registerSingleton<ActiveReminderManager>(
        ActiveReminderManager(
          taskRepository: getIt<TaskRepository>(),
          taskReminderService: getIt<TaskReminderService>(),
          retryDelay: reminderRetryDelay,
        ),
      )
      ..registerSingleton<TaskScheduleManager>(
        TaskScheduleManager(
          taskReminderService: getIt<TaskReminderService>(),
          reminderCoordinator: getIt<ActiveReminderManager>(),
        ),
      )
      ..registerSingleton<TaskCalendarProjectionService>(
        TaskCalendarProjectionService(repository: getIt<TaskRepository>()),
      )
      ..registerSingleton<ChecklistViewPreferenceRepository>(
        ChecklistViewPreferenceRepository(isar: isar),
      )
      ..registerSingleton<TaskClassificationService>(
        TaskClassificationService(getIt<TaskRepository>()),
      )
      ..registerSingleton<TaskContentService>(
        TaskContentService(
          getIt<TaskRepository>(),
          reminderService: getIt<TaskReminderService>(),
          reminderCoordinator: getIt<ActiveReminderManager>(),
        ),
      )
      ..registerSingleton<TaskCreationService>(
        TaskCreationService(
          taskRepository: getIt<TaskRepository>(),
          reminderService: getIt<TaskReminderService>(),
          scheduleManager: getIt<TaskScheduleManager>(),
          reminderCoordinator: getIt<ActiveReminderManager>(),
        ),
      )
      ..registerSingleton<TaskScheduleService>(
        TaskScheduleService(
          getIt<TaskRepository>(),
          getIt<TaskScheduleManager>(),
        ),
      )
      ..registerSingleton<TaskOrganizationService>(
        TaskOrganizationService(getIt<TaskRepository>()),
      )
      ..registerSingleton<TaskCompletionService>(
        TaskCompletionService(
          getIt<TaskRepository>(),
          reminderService: getIt<TaskReminderService>(),
          reminderCoordinator: getIt<ActiveReminderManager>(),
        ),
      )
      ..registerSingleton<TaskTrashService>(
        TaskTrashService(
          getIt<TaskRepository>(),
          reminderService: getIt<TaskReminderService>(),
          reminderCoordinator: getIt<ActiveReminderManager>(),
          attachmentService: getIt<AttachmentService>(),
          checklistExists: (checklistId) async =>
              await getIt<ChecklistRepository>().selectById(checklistId) !=
              null,
        ),
      )
      ..registerSingleton<TaskBatchService>(
        TaskBatchService(
          classificationService: getIt<TaskClassificationService>(),
          scheduleService: getIt<TaskScheduleService>(),
          organizationService: getIt<TaskOrganizationService>(),
          trashService: getIt<TaskTrashService>(),
        ),
      )
      ..registerSingleton<TaskGroupingService>(
        TaskGroupingService(
          taskRepository: getIt<TaskRepository>(),
          classificationService: getIt<TaskClassificationService>(),
          organizationService: getIt<TaskOrganizationService>(),
          scheduleService: getIt<TaskScheduleService>(),
        ),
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

class TaskCapabilityTestDriver {
  TaskCapabilityTestDriver(this.harness);

  final TaskTestHarness harness;

  Future<Task> addTask(Task task, {TaskSchedule? schedule}) async {
    final result = await harness.creationService.create(
      task,
      schedule: schedule,
    );
    return (await harness.taskRepository.selectById(result.primaryTaskId!))!;
  }

  Future<TaskMutationResult> deleteTask(Task task) =>
      harness.trashService.moveToTrash(task.id);

  Future<TaskMutationResult> applyTaskSchedule(
    Task task,
    TaskSchedule schedule,
  ) => harness.scheduleService.reschedule(task.id, schedule);

  Future<TaskMutationResult> updateTaskIsDone(Task task, bool value) =>
      harness.completionService.setCompleted(task.id, value);

  Future<TaskMutationResult> updateTitle(Task task, String title) =>
      harness.contentService.rename(task.id, title);

  Future<TaskMutationResult> updateDescription(Task task, String description) =>
      harness.contentService.changeDescription(task.id, description);

  Future<TaskMutationResult> copyTask(Task task) async {
    Future<int> copyTree(Task source, int? parentId) async {
      final copy = source.copyWith(
        name: '${source.name} (副本)',
        parentTaskId: parentId,
        copyId: false,
      );
      final created = await addTask(copy);
      final children = await harness.taskRepository.selectByParentId(source.id);
      for (final child in children) {
        await copyTree(child, created.id);
      }
      return created.id;
    }

    final id = await copyTree(task, task.parentTaskId);
    final created = (await harness.taskRepository.selectById(id))!;
    return TaskMutationResult(
      primaryTaskId: id,
      revisions: {id: created.revision},
    );
  }
}
