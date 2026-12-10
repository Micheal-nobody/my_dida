import 'dart:io';

import 'package:get_it/get_it.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/config/app_config.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/events/event_bus.dart';
import 'package:my_dida/core/logger/logger.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/calendar/models/calendar_page_config.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/models/checklist_root_order.dart';
import 'package:my_dida/features/checklist/models/checklist_view_preference.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/checklist/repositories/checklist_view_preference_repository.dart';
import 'package:my_dida/features/checklist/services/checklist_column_membership_port.dart';
import 'package:my_dida/features/checklist/services/checklist_lifecycle_manager.dart';
import 'package:my_dida/features/checklist/services/checklist_organization_manager.dart';
import 'package:my_dida/features/data_transfer/services/data_transfer_service.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/models/habit_check_in_record.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/habits/repositories/habit_check_in_record_repository.dart';
import 'package:my_dida/features/habits/repositories/habit_repository.dart';
import 'package:my_dida/features/habits/services/habit_command_service.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_config.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_session_state.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_record_repository.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_repository.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_engine.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_notification.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/active_reminder_manager.dart';
import 'package:my_dida/features/tasks/services/active_reminder_message_service.dart';
import 'package:my_dida/features/tasks/services/attachment_service.dart';
import 'package:my_dida/features/tasks/services/flutter_local_task_reminder_scheduler.dart';
import 'package:my_dida/features/tasks/services/isar_checklist_column_membership_adapter.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';
import 'package:my_dida/features/tasks/services/task_batch_service.dart';
import 'package:my_dida/features/tasks/services/task_classification_service.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/services/task_content_service.dart';
import 'package:my_dida/features/tasks/services/task_creation_service.dart';
import 'package:my_dida/features/tasks/services/task_event_listener.dart';
import 'package:my_dida/features/tasks/services/task_grouping_service.dart';
import 'package:my_dida/features/tasks/services/task_notification_navigation_service.dart';
import 'package:my_dida/features/tasks/services/task_organization_service.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_manager.dart';
import 'package:my_dida/features/tasks/services/task_schedule_service.dart';
import 'package:my_dida/features/tasks/services/task_trash_service.dart';
import 'package:path_provider/path_provider.dart';

final GetIt getIt = GetIt.instance;

Future<void> setupLocator(AppConfig config) async {
  // 注册全局环境配置
  getIt
    ..registerSingleton<AppConfig>(config)
    // 注册事件总线
    ..registerSingleton<EventBus>(EventBus());

  /// 初始化并注册 Isar 实例
  final isar = await initializeIsar(config);
  getIt.registerSingleton<Isar>(isar);

  await ensureDefaultChecklist(isar);

  // 注册数据库操作服务
  getIt
    ..registerSingleton<AppMessageService>(AppMessageService())
    ..registerSingleton<SidebarConfigProvider>(SidebarConfigProvider())
    ..registerSingleton<TaskNotificationNavigationService>(
      TaskNotificationNavigationService(),
    )
    ..registerSingleton<NotificationService>(NotificationService())
    ..registerSingleton<AttachmentService>(AttachmentServiceImpl())
    ..registerSingleton<TaskRepository>(TaskRepository())
    ..registerSingleton<NotificationRepository>(NotificationRepository())
    ..registerSingleton<ChecklistRepository>(ChecklistRepository())
    ..registerSingleton<HabitRepository>(HabitRepository())
    ..registerSingleton<PomodoroRecordRepository>(PomodoroRecordRepository())
    ..registerSingleton<PomodoroRepository>(PomodoroRepository())
    ..registerSingleton<HabitCheckInRecordRepository>(
      HabitCheckInRecordRepository(),
    )
    ..registerSingleton<TaskReminderSchedulerPort>(
      FlutterLocalTaskReminderScheduler(),
    )
    ..registerSingleton<TaskReminderService>(
      TaskReminderService(scheduler: getIt<TaskReminderSchedulerPort>()),
    )
    ..registerSingleton<ActiveReminderManager>(
      ActiveReminderManager(
        taskRepository: getIt<TaskRepository>(),
        taskReminderService: getIt<TaskReminderService>(),
      ),
    )
    ..registerSingleton<TaskScheduleManager>(
      TaskScheduleManager(
        taskReminderService: getIt<TaskReminderService>(),
        reminderCoordinator: getIt<ActiveReminderManager>(),
      ),
    )
    ..registerSingleton<ActiveReminderMessageService>(
      ActiveReminderMessageService(
        reminderManager: getIt<ActiveReminderManager>(),
      ),
    )
    ..registerSingleton<ChecklistViewPreferenceRepository>(
      ChecklistViewPreferenceRepository(),
    )
    ..registerSingleton<TaskCalendarProjectionService>(
      TaskCalendarProjectionService(repository: getIt<TaskRepository>()),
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
            await getIt<ChecklistRepository>().selectById(checklistId) != null,
      ),
    )
    ..registerSingleton<TaskGroupingService>(
      TaskGroupingService(
        taskRepository: getIt<TaskRepository>(),
        classificationService: getIt<TaskClassificationService>(),
        organizationService: getIt<TaskOrganizationService>(),
        scheduleService: getIt<TaskScheduleService>(),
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
    ..registerSingleton<HabitCommandService>(
      HabitCommandService(
        habitRepository: getIt<HabitRepository>(),
        recordRepository: getIt<HabitCheckInRecordRepository>(),
      ),
    )
    ..registerSingleton<ChecklistLifecycleManager>(
      ChecklistLifecycleManager(
        checklistRepository: getIt<ChecklistRepository>(),
        messageService: getIt<AppMessageService>(),
      ),
    )
    ..registerSingleton<ChecklistColumnMembershipPort>(
      IsarChecklistColumnMembershipAdapter(),
    )
    ..registerSingleton<ChecklistOrganizationManager>(
      ChecklistOrganizationManager(
        columnMembershipPort: getIt<ChecklistColumnMembershipPort>(),
      ),
    )
    ..registerSingleton<PomodoroEngine>(
      PomodoroEngineImpl.dependencies(
        pomodoroRecordRepository: getIt<PomodoroRecordRepository>(),
        pomodoroRepository: getIt<PomodoroRepository>(),
        eventBus: getIt<EventBus>(),
        notificationService: getIt<NotificationService>(),
        checklistRepository: getIt<ChecklistRepository>(),
        isar: getIt<Isar>(),
      ),
    )
    ..registerFactory<ChecklistProvider>(
      () => ChecklistProvider(
        checklistRepository: getIt<ChecklistRepository>(),
        checklistLifecycleManager: getIt<ChecklistLifecycleManager>(),
        organizationManager: getIt<ChecklistOrganizationManager>(),
      ),
    )
    ..registerFactory<HabitProvider>(
      () => HabitProvider(habitRepository: getIt<HabitRepository>()),
    )
    ..registerFactory<TaskProvider>(
      () => TaskProvider(
        taskRepository: getIt<TaskRepository>(),
        viewPreferenceRepository: getIt<ChecklistViewPreferenceRepository>(),
        taskCalendarProjectionService: getIt<TaskCalendarProjectionService>(),
      ),
    )
    ..registerFactoryParam<TaskPageProvider, ChecklistRef, List<ChecklistRef>>(
      (checklist, allChecklists) => TaskPageProvider(
        taskRepository: getIt<TaskRepository>(),
        viewPreferenceRepository: getIt<ChecklistViewPreferenceRepository>(),
        groupingService: getIt<TaskGroupingService>(),
        trashService: getIt<TaskTrashService>(),
        currentChecklist: checklist,
        allChecklists: allChecklists,
      ),
    )
    ..registerFactory<PomodoroProvider>(
      () => PomodoroProvider(engine: getIt<PomodoroEngine>()),
    )
    ..registerSingleton<DataTransferService>(DataTransferService())
    // 注册并立即拉起任务事件协同监听器
    ..registerSingleton<TaskEventListener>(
      TaskEventListener(reminderCoordinator: getIt<ActiveReminderManager>()),
    );

  await getIt<TaskEventListener>().reconcileChecklistReferences();

  logger.i('初始化 Isar 完成！');
  getIt<ActiveReminderMessageService>().initialize();
}

Future<void> ensureDefaultChecklist(Isar isar) async {
  final defaultBox = await isar.checklists.get(
    AppConstants.defaultCheckList.id,
  );
  if (defaultBox != null) {
    return;
  }

  final existingDefaultBox = await isar.checklists
      .where()
      .nameEqualTo('收集箱')
      .findFirst();
  if (existingDefaultBox != null) {
    logger.w('已存在名为“收集箱”的清单，但默认 ID 缺失，跳过重复初始化。');
    return;
  }

  await isar.writeTxn(() async {
    final box = Checklist(name: '收集箱', role: ChecklistRole.inbox)
      ..id = AppConstants.defaultCheckList.id;
    await isar.checklists.put(box);
  });
}

Future<Isar> initializeIsar(AppConfig config) async {
  final dir = await getApplicationDocumentsDirectory();
  // During Hot Restart, a native Isar instance may still be alive.
  // Reuse the existing instance if it's already open to avoid lock waits.
  if (Isar.instanceNames.isNotEmpty) {
    final existing = Isar.getInstance(config.dbName);
    if (existing != null) {
      return existing;
    }
  }

  await _deleteObsoleteDatabases(dir.path, config.obsoleteDbNames);

  return Isar.open(
    [
      TaskSchema,
      NotificationSchema,
      TaskNotificationSchema,
      ChecklistViewPreferenceSchema,
      ChecklistSchema,
      ChecklistFolderSchema,
      ChecklistRootOrderSchema,
      ChecklistColumnSchema,
      HabitSchema,
      SidebarConfigSchema,
      PomodoroRecordSchema,
      CalendarPageConfigSchema,
      HabitCheckInRecordSchema,
      PomodoroSchema,
      PomodoroConfigSchema,
      PomodoroSessionStateSchema,
    ],
    directory: dir.path,
    name: config.dbName,
  );
}

Future<void> _deleteObsoleteDatabases(
  String directory,
  List<String> databaseNames,
) async {
  const knownSuffixes = ['.isar', '.isar.lck', '.isar-lock'];
  for (final name in databaseNames) {
    final openInstance = Isar.getInstance(name);
    if (openInstance != null) {
      await openInstance.close(deleteFromDisk: true);
    }
    for (final suffix in knownSuffixes) {
      final file = File('$directory${Platform.pathSeparator}$name$suffix');
      if (await file.exists()) await file.delete();
    }
  }
}
