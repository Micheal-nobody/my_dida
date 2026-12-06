import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/config/app_config.dart';
import 'package:my_dida/core/config/prod_config.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/logger/logger.dart';
import 'package:my_dida/core/router/go_router.dart';
import 'package:my_dida/core/themes/app_theme.dart';
import 'package:my_dida/core/themes/app_theme_controller.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/calendar/adapters/provider_calendar_data_sources.dart';
import 'package:my_dida/features/calendar/providers/calendar_page_provider.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/habits/services/habit_command_service.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart'
    as settings;
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/services/active_reminder_manager.dart';
import 'package:my_dida/features/tasks/services/attachment_service.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';
import 'package:my_dida/features/tasks/services/task_batch_service.dart';
import 'package:my_dida/features/tasks/services/task_classification_service.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/services/task_content_service.dart';
import 'package:my_dida/features/tasks/services/task_creation_service.dart';
import 'package:my_dida/features/tasks/services/task_notification_navigation_service.dart';
import 'package:my_dida/features/tasks/services/task_organization_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_service.dart';
import 'package:my_dida/features/tasks/services/task_trash_service.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

void main() => mainCommon(ProdConfig());

List<SingleChildWidget> genHabitProvider() {
  return [
    ChangeNotifierProvider(create: (context) => getIt<HabitProvider>()),
    Provider<HabitCommandService>.value(value: getIt<HabitCommandService>()),
  ];
}

List<SingleChildWidget> genTaskProvider() {
  return [
    ChangeNotifierProvider(create: (_) => getIt<TaskProvider>()),
    Provider<TaskCreationService>.value(value: getIt<TaskCreationService>()),
    Provider<TaskContentService>.value(value: getIt<TaskContentService>()),
    Provider<TaskClassificationService>.value(
      value: getIt<TaskClassificationService>(),
    ),
    Provider<TaskScheduleService>.value(value: getIt<TaskScheduleService>()),
    Provider<TaskOrganizationService>.value(
      value: getIt<TaskOrganizationService>(),
    ),
    Provider<TaskCompletionService>.value(
      value: getIt<TaskCompletionService>(),
    ),
    Provider<TaskTrashService>.value(value: getIt<TaskTrashService>()),
    Provider<TaskBatchService>.value(value: getIt<TaskBatchService>()),
    ChangeNotifierProxyProvider<ChecklistProvider, TaskPageProvider>(
      create: (context) {
        return getIt<TaskPageProvider>(
          param1: Provider.of<ChecklistProvider>(
            context,
            listen: false,
          ).currentCheckList,
          param2: Provider.of<ChecklistProvider>(
            context,
            listen: false,
          ).allCheckLists,
        );
      },
      update: (context, checklistProvider, previous) {
        if (previous == null) {
          return getIt<TaskPageProvider>(
            param1: Provider.of<ChecklistProvider>(
              context,
              listen: false,
            ).currentCheckList,
            param2: Provider.of<ChecklistProvider>(
              context,
              listen: false,
            ).allCheckLists,
          );
        }

        if (checklistProvider.currentCheckList == previous.currentChecklist &&
            listEquals(
              checklistProvider.allCheckLists,
              previous.allChecklists,
            )) {
          return previous;
        }

        unawaited(
          previous.updateChecklistState(
            checklistProvider.currentCheckList,
            checklistProvider.allCheckLists,
          ),
        );
        return previous;
      },
    ),
  ];
}

void mainCommon(AppConfig config) async {
  // ensureInitialized() 方法的作用是确保 Flutter 运行时环境已经初始化完毕。
  WidgetsFlutterBinding.ensureInitialized();

  // 初始化 Isar 数据库
  await setupLocator(config);

  // 初始化本地通知
  await getIt<NotificationService>().initialize();

  // 异步清理孤儿附件目录，不阻塞启动
  unawaited(_runAttachmentCleanup());

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppThemeController()),
        ChangeNotifierProvider(create: (context) => getIt<ChecklistProvider>()),
        ChangeNotifierProvider(create: (context) => getIt<PomodoroProvider>()),
        ChangeNotifierProvider.value(value: getIt<SidebarConfigProvider>()),

        ...genTaskProvider(),

        ...genHabitProvider(),

        ChangeNotifierProxyProvider2<
          TaskProvider,
          HabitProvider,
          CalendarPageProvider
        >(
          create: (context) => CalendarPageProvider(),
          update: (context, taskProvider, habitProvider, previous) =>
              (previous ?? CalendarPageProvider())..updateDependencies(
                ProviderCalendarTaskSource(taskProvider),
                ProviderCalendarHabitSource(habitProvider),
              ),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final TaskNotificationNavigationService _navigationService;
  late final StreamSubscription<int> _taskSelectionSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _navigationService = getIt<TaskNotificationNavigationService>();
    _taskSelectionSubscription = _navigationService.taskSelections.listen(
      _openTaskDetailRoute,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pendingTaskId = _navigationService.consumePendingTaskId();
      if (pendingTaskId != null) {
        _openTaskDetailRoute(pendingTaskId);
      }
    });

    unawaited(getIt<ActiveReminderManager>().enterForeground());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _taskSelectionSubscription.cancel();
    getIt<ActiveReminderManager>().stopForegroundCheck();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(getIt<ActiveReminderManager>().enterForeground());
    } else {
      unawaited(getIt<ActiveReminderManager>().enterBackground());
    }
  }

  Future<void> _openTaskDetailRoute(int taskId) async {
    if (!mounted) {
      return;
    }

    final navContext = rootNavigatorKey.currentContext;
    if (navContext == null) {
      return;
    }

    final task = await Provider.of<TaskProvider>(
      navContext,
      listen: false,
    ).getById(taskId);
    if (!mounted || task == null) {
      return;
    }
    if (!navContext.mounted) {
      return;
    }

    TaskDetailPage.show(
      navContext,
      task,
      initialChildSize: 1.0,
      snapSizes: const [1.0],
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<AppThemeController>();
    final sidebarConfig = context.watch<SidebarConfigProvider>().config;
    final themeMode = switch (sidebarConfig.theme) {
      settings.AppTheme.system => ThemeMode.system,
      settings.AppTheme.light => ThemeMode.light,
      settings.AppTheme.dark => ThemeMode.dark,
    };
    return MaterialApp.router(
      title: 'My dida',
      theme: AppTheme.light(themeController.palette),
      darkTheme: AppTheme.dark(themeController.palette),
      themeMode: themeMode,
      scaffoldMessengerKey: getIt<AppMessageService>().scaffoldMessengerKey,

      /// 路由配置
      routerConfig: goRouter,

      /// builder 作用是 在 MaterialApp.router 构建任意子组件时，插入额外的 widget
      /// 只不过这里没有插入而是直接返回了child，原因：Material.router会创建新的context，导致子widget无法通过context获取Provider，所以通过builder传入 MultiProvider 的context，
      builder: (context, child) => child!,

      // 本地化：强制中文并提供所需 delegate（含 Cupertino）
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}

Future<void> _runAttachmentCleanup() async {
  try {
    final isar = getIt<Isar>();
    final taskIds = await isar.tasks.where().idProperty().findAll();
    await getIt<AttachmentService>().cleanupOrphans(taskIds);
  } catch (e) {
    logger.e('启动扫描清理孤儿附件目录异常: $e');
  }
}
