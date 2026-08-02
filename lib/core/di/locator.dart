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
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/checklist/services/checklist_column_membership_port.dart';
import 'package:my_dida/features/checklist/services/checklist_lifecycle_manager.dart';
import 'package:my_dida/features/checklist/services/checklist_organization_manager.dart';
import 'package:my_dida/features/data_transfer/services/data_transfer_service.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/models/habit_check_in_record.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/habits/repositories/habit_check_in_record_repository.dart';
import 'package:my_dida/features/habits/repositories/habit_repository.dart';
import 'package:my_dida/features/habits/services/habit_lifecycle_manager.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_config.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_record_repository.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_repository.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_engine.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_view_preference.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_view_preference_repository.dart';
import 'package:my_dida/features/tasks/services/active_reminder_manager.dart';
import 'package:my_dida/features/tasks/services/active_reminder_message_service.dart';
import 'package:my_dida/features/tasks/services/attachment_service.dart';
import 'package:my_dida/features/tasks/services/flutter_local_task_reminder_scheduler.dart';
import 'package:my_dida/features/tasks/services/isar_checklist_column_membership_adapter.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';
import 'package:my_dida/features/tasks/services/task_event_listener.dart';
import 'package:my_dida/features/tasks/services/task_lifecycle_manager.dart';
import 'package:my_dida/features/tasks/services/task_notification_navigation_service.dart';
import 'package:my_dida/features/tasks/services/task_organization_manager.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_manager.dart';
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
    ..registerSingleton<SidebarConfigProvider>(
      SidebarConfigProvider(
        reconcileReminders: () async {
          if (getIt.isRegistered<ActiveReminderManager>()) {
            await getIt<ActiveReminderManager>().reconcileScheduledReminders();
          }
        },
      ),
    )
    ..registerSingleton<TaskNotificationNavigationService>(
      TaskNotificationNavigationService(),
    )
    ..registerSingleton<NotificationService>(NotificationService())
    ..registerSingleton<AttachmentService>(AttachmentServiceImpl())
    ..registerSingleton<TaskRepository>(TaskRepository())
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
    ..registerSingleton<ActiveReminderMessageService>(
      ActiveReminderMessageService(
        reminderManager: getIt<ActiveReminderManager>(),
      ),
    )
    ..registerSingleton<TaskViewPreferenceRepository>(
      TaskViewPreferenceRepository(),
    )
    ..registerSingleton<TaskCalendarProjectionService>(
      TaskCalendarProjectionService(repository: getIt<TaskRepository>()),
    )
    ..registerSingleton<TaskLifecycleManager>(
      TaskLifecycleManager(
        taskRepository: getIt<TaskRepository>(),
        taskReminderService: getIt<TaskReminderService>(),
        taskScheduleManager: getIt<TaskScheduleManager>(),
        defaultTaskTimezone:
            getIt<SidebarConfigProvider>().resolveDefaultTaskTimezone,
        useFloatingTaskTime: () async =>
            getIt<SidebarConfigProvider>().config.useFloatingTaskTime,
        checklistExists: (checklistId) async =>
            await getIt<ChecklistRepository>().selectById(checklistId) != null,
      ),
    )
    ..registerSingleton<TaskOrganizationManager>(TaskOrganizationManager())
    ..registerSingleton<HabitLifecycleManager>(
      HabitLifecycleManager(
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
      PomodoroEngineImpl(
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
      () => HabitProvider(
        habitRepository: getIt<HabitRepository>(),
        recordRepository: getIt<HabitCheckInRecordRepository>(),
        habitLifecycleManager: getIt<HabitLifecycleManager>(),
      ),
    )
    ..registerFactoryParam<TaskProvider, ChecklistVO?, void>(
      (checklist, _) => TaskProvider(
        taskRepository: getIt<TaskRepository>(),
        taskLifecycleManager: getIt<TaskLifecycleManager>(),
        taskOrganizationManager: getIt<TaskOrganizationManager>(),
        viewPreferenceRepository: getIt<TaskViewPreferenceRepository>(),
        taskCalendarProjectionService: getIt<TaskCalendarProjectionService>(),
        currentChecklist: checklist,
      ),
    )
    ..registerFactory<PomodoroProvider>(
      () => PomodoroProvider(engine: getIt<PomodoroEngine>()),
    )
    ..registerSingleton<DataTransferService>(DataTransferService())
    // 注册并立即拉起任务事件协同监听器
    ..registerSingleton<TaskEventListener>(TaskEventListener());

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

  return Isar.open(
    [
      TaskSchema,
      TaskViewPreferenceSchema,
      ChecklistSchema,
      ChecklistFolderSchema,
      ChecklistColumnSchema,
      HabitSchema,
      SidebarConfigSchema,
      PomodoroRecordSchema,
      CalendarPageConfigSchema,
      HabitCheckInRecordSchema,
      PomodoroSchema,
      PomodoroConfigSchema,
    ],
    directory: dir.path,
    name: config.dbName,
  );
}
