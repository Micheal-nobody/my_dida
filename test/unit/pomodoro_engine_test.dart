import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/events/event_bus.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_config.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_ticker.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_record_repository.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_repository.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_engine.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';
import 'package:my_dida/features/tasks/services/task_notification_navigation_service.dart';

PomodoroEngineImpl createEngine() => PomodoroEngineImpl(
  pomodoroRecordRepository: getIt<PomodoroRecordRepository>(),
  pomodoroRepository: getIt<PomodoroRepository>(),
  eventBus: getIt<EventBus>(),
  notificationService: getIt<NotificationService>(),
  checklistRepository: getIt<ChecklistRepository>(),
  isar: getIt<Isar>(),
);

void main() {
  late Isar isar;
  late Directory tempDir;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await getIt.reset();

    tempDir = await Directory.systemTemp.createTemp(
      'my_dida_pomodoro_engine_test_',
    );
    isar = await Isar.open(
      [
        TaskSchema,
        HabitSchema,
        ChecklistSchema,
        SidebarConfigSchema,
        PomodoroRecordSchema,
        PomodoroSchema,
        PomodoroConfigSchema,
      ],
      directory: tempDir.path,
      name: 'pomodoro_engine_test_${DateTime.now().microsecondsSinceEpoch}',
    );

    getIt
      ..registerSingleton<Isar>(isar)
      ..registerSingleton<AppMessageService>(AppMessageService())
      ..registerSingleton<EventBus>(EventBus())
      ..registerSingleton<TaskNotificationNavigationService>(
        TaskNotificationNavigationService(),
      )
      ..registerSingleton<TaskRepository>(TaskRepository())
      ..registerSingleton<ChecklistRepository>(ChecklistRepository())
      ..registerSingleton<PomodoroRecordRepository>(PomodoroRecordRepository())
      ..registerSingleton<PomodoroRepository>(PomodoroRepository())
      ..registerSingleton<NotificationService>(NotificationService());

    getIt<PomodoroRecordRepository>();
  });

  tearDown(() async {
    await getIt.reset();
    await isar.close(deleteFromDisk: true);
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('PomodoroEngineImpl 单元测试', () {
    test('初始化状态验证', () async {
      final engine = createEngine();

      await engine.initialization;

      expect(engine.status, PomodoroStatus.idle);
      expect(engine.duration, 25 * 60);
      expect(engine.isRunning, false);
      expect(engine.isPaused, false);
      expect(engine.customPomodoros.isEmpty, true);

      engine.dispose();
    });

    test('开始、暂停、继续和放弃流转', () async {
      final engine = createEngine();

      await engine.initialization;

      engine.start();
      expect(engine.status, PomodoroStatus.focus);
      expect(engine.isRunning, true);

      engine.pause();
      expect(engine.isPaused, true);

      engine.resume();
      expect(engine.isPaused, false);

      await engine.abandon();
      expect(engine.status, PomodoroStatus.idle);
      expect(engine.isRunning, false);

      engine.dispose();
    });

    test('添加自定义番茄钟并激活', () async {
      final engine = createEngine();

      await engine.initialization;

      await engine.addPomodoro('帕梅拉拉伸', 30);
      expect(engine.customPomodoros.length, 1);
      expect(engine.customPomodoros[0].name, '帕梅拉拉伸');

      engine.setActivePomodoro(engine.customPomodoros[0]);
      expect(engine.activePomodoro?.name, '帕梅拉拉伸');
      expect(engine.duration, 30 * 60);

      engine.dispose();
    });

    test('后台挂起模拟与时间补偿测试', () async {
      final engine = createEngine();

      await engine.initialization;

      // 1. 开启计时器，初始应当是 25分钟
      engine.start();
      expect(engine.isRunning, true);
      expect(engine.duration, 25 * 60);

      // 2. 模拟切入后台
      engine
        ..didChangeAppLifecycleState(AppLifecycleState.paused)
        // 3. 将上一次嘀嗒时间设定为 10 秒前，模拟在后台经过了 10 秒
        ..lastTickTimeForTesting = DateTime.now().subtract(
          const Duration(seconds: 10),
        )
        // 4. 切回前台，应该立即触发时间补偿（减少 10 秒）
        ..didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(engine.duration, 25 * 60 - 10);

      // 5. 模拟在后台经过了超出剩余时长的时间（比如 30 分钟）
      engine
        ..didChangeAppLifecycleState(AppLifecycleState.paused)
        ..lastTickTimeForTesting = DateTime.now().subtract(
          const Duration(minutes: 30),
        )
        // 6. 切回前台，应该立即触发时间补偿，完成番茄钟并流转到休息状态
        ..didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(engine.status, PomodoroStatus.shortBreak); // 默认流转为短休
      expect(engine.duration, 5 * 60); // 短休 5 分钟

      engine.dispose();
    });
  });
}
