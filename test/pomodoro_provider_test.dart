import 'dart:io';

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
import 'package:my_dida/features/pomodoro/models/pomodoro_session_state.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_record_repository.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_repository.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_engine.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';
import 'package:my_dida/features/tasks/services/task_notification_navigation_service.dart';

PomodoroProvider createProvider() => PomodoroProvider(
  disposeEngineOnDispose: true,
  engine: PomodoroEngineImpl.dependencies(
    pomodoroRecordRepository: getIt<PomodoroRecordRepository>(),
    pomodoroRepository: getIt<PomodoroRepository>(),
    eventBus: getIt<EventBus>(),
    notificationService: getIt<NotificationService>(),
    checklistRepository: getIt<ChecklistRepository>(),
    isar: getIt<Isar>(),
  ),
);

void main() {
  late Isar isar;
  late Directory tempDir;
  late PomodoroRecordRepository pomodoroRecordRepository;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await getIt.reset();

    tempDir = await Directory.systemTemp.createTemp('my_dida_pomodoro_test_');
    isar = await Isar.open(
      [
        TaskSchema,
        HabitSchema,
        ChecklistSchema,
        SidebarConfigSchema,
        PomodoroRecordSchema,
        PomodoroSchema,
        PomodoroConfigSchema,
        PomodoroSessionStateSchema,
      ],
      directory: tempDir.path,
      name: 'Pomodoro_test_${DateTime.now().microsecondsSinceEpoch}',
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
      // 注册一个最小化的 NotificationService 依赖
      ..registerSingleton<NotificationService>(NotificationService());

    pomodoroRecordRepository = getIt<PomodoroRecordRepository>();
  });

  tearDown(() async {
    await getIt.reset();
    await isar.close(deleteFromDisk: true);
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('PomodoroProvider 计时状态测试', () {
    test('初始状态应该为空闲，计时为25分钟', () async {
      final provider = createProvider();
      await provider.initialization;

      expect(provider.status, PomodoroStatus.idle);
      expect(provider.duration, 25 * 60);
      expect(provider.isRunning, false);
      expect(provider.isPaused, false);
    });

    test('选择不同快捷时间应该改变计时时长', () async {
      final provider = createProvider();
      await provider.initialization;

      provider.selectShortBreak();
      expect(provider.status, PomodoroStatus.shortBreak);
      expect(provider.duration, 5 * 60);

      provider.selectLongBreak();
      expect(provider.status, PomodoroStatus.longBreak);
      expect(provider.duration, 15 * 60);

      provider.selectFocus();
      expect(provider.status, PomodoroStatus.idle);
      expect(provider.duration, 25 * 60);
    });

    test('关联任务应该更新 associatedTask 属性', () async {
      final provider = createProvider();
      await provider.initialization;

      final task = Task(name: '测试专注任务', initialTime: TaskTime(isAllDay: true));
      provider.setAssociatedTask(task);

      expect(provider.associatedTask?.name, '测试专注任务');

      provider.setAssociatedTask(null);
      expect(provider.associatedTask, null);
    });

    test('开始计时应该切换状态为专注中并启动运行', () async {
      final provider = createProvider();
      await provider.initialization;

      provider.start();
      expect(provider.status, PomodoroStatus.focus);
      expect(provider.isRunning, true);
      expect(provider.isPaused, false);

      provider.pause();
      expect(provider.isRunning, true);
      expect(provider.isPaused, true);

      provider.resume();
      expect(provider.isRunning, true);
      expect(provider.isPaused, false);

      provider.dispose();
    });

    test('在未开始专注前放弃番茄钟不应该记录在数据库', () async {
      final provider = createProvider();
      await provider.initialization;

      await provider.abandon();
      final records = await pomodoroRecordRepository.selectAll();
      expect(records.isEmpty, true);
    });

    test('自定义番茄钟的增删、激活和统计测试', () async {
      final provider = createProvider();
      await provider.initialization;

      await provider.loadPomodoros();
      expect(provider.customPomodoros.isEmpty, true);

      // 添加自定义番茄钟
      await provider.addPomodoro('帕梅拉', 40);
      expect(provider.customPomodoros.length, 1);
      expect(provider.customPomodoros[0].name, '帕梅拉');
      expect(provider.customPomodoros[0].focusMinutes, 40);

      // 激活自定义番茄钟
      provider.setActivePomodoro(provider.customPomodoros[0]);
      expect(provider.activePomodoro?.name, '帕梅拉');
      expect(provider.duration, 40 * 60);

      // 统计测试 (今天累计)
      int todayMins = await provider.getPomodoroTodayMinutes(
        provider.customPomodoros[0].id,
      );
      expect(todayMins, 0);

      // 模拟专注完成记录
      final record = PomodoroRecord(
        pomodoroId: provider.customPomodoros[0].id,
        taskName: '帕梅拉',
        categoryName: '自定义番茄钟',
        startTime: DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
          12,
        ),
        endTime: DateTime.now(),
        durationMinutes: 40,
      );
      await pomodoroRecordRepository.insert(record);

      todayMins = await provider.getPomodoroTodayMinutes(
        provider.customPomodoros[0].id,
      );
      expect(todayMins, 40);

      final totalStats = await provider.getPomodoroPresetStats(
        provider.customPomodoros[0].id,
      );
      expect(totalStats.completedCount, 1);
      expect(totalStats.totalMinutes, 40);

      // 删除自定义番茄钟
      final pomodoroId = provider.customPomodoros[0].id;
      await provider.deletePomodoro(pomodoroId);
      expect(provider.customPomodoros.isEmpty, true);
      expect(provider.activePomodoro, null);
    });

    test('按预设查询记录与手动写入记录测试', () async {
      final provider = createProvider();
      await provider.initialization;

      // 创建两个自定义番茄钟
      await provider.addPomodoro('预设A', 30);
      await provider.addPomodoro('预设B', 45);
      final presetA = provider.customPomodoros.firstWhere(
        (p) => p.name == '预设A',
      );
      final presetB = provider.customPomodoros.firstWhere(
        (p) => p.name == '预设B',
      );

      // 两个预设各写入一条记录，预设B 的记录开始时间更晚
      final now = DateTime.now();
      final baseStart = DateTime(now.year, now.month, now.day, 10);
      await pomodoroRecordRepository.insert(
        PomodoroRecord(
          pomodoroId: presetA.id,
          taskName: '预设A',
          categoryName: '自定义番茄钟',
          startTime: baseStart,
          endTime: baseStart.add(const Duration(minutes: 30)),
          durationMinutes: 30,
        ),
      );
      await pomodoroRecordRepository.insert(
        PomodoroRecord(
          pomodoroId: presetB.id,
          taskName: '预设B',
          categoryName: '自定义番茄钟',
          startTime: baseStart.add(const Duration(hours: 1)),
          endTime: baseStart.add(const Duration(hours: 1, minutes: 45)),
          durationMinutes: 45,
        ),
      );

      // 按预设A 查询只返回自己的已完成记录
      final presetARecords = await provider.getCompletedPomodoroRecords(
        presetA.id,
      );
      expect(presetARecords.length, 1);
      expect(presetARecords.first.pomodoroId, presetA.id);

      // 手动写入一条更晚的已完成记录
      final addedStart = baseStart.add(const Duration(hours: 2));
      await provider.addRecord(
        PomodoroRecord(
          pomodoroId: presetA.id,
          taskName: '预设A',
          categoryName: '自定义番茄钟',
          startTime: addedStart,
          endTime: addedStart.add(const Duration(minutes: 30)),
          durationMinutes: 30,
        ),
      );

      // 查询结果包含新记录，并按开始时间倒序排列
      final afterAdd = await provider.getCompletedPomodoroRecords(presetA.id);
      expect(afterAdd.length, 2);
      expect(afterAdd.first.startTime, addedStart);
      expect(afterAdd.first.startTime.isAfter(afterAdd.last.startTime), true);

      // 统计相应增加：共 2 条已完成记录，合计 60 分钟
      final totalStats = await provider.getPomodoroPresetStats(presetA.id);
      expect(totalStats.completedCount, 2);
      expect(totalStats.totalMinutes, 60);
    });

    test('在 Provider 运行中更新设置，定时器不应被停止', () async {
      final provider = createProvider();
      await provider.initialization;

      provider.start();
      expect(provider.isRunning, true);
      expect(provider.status, PomodoroStatus.focus);

      // 更新设置
      await provider.updateSettings(shortMin: 10, longMin: 20);

      // provider 应该保持运行状态，且时间没有被重置
      expect(provider.isRunning, true);
      expect(provider.status, PomodoroStatus.focus);
      expect(provider.duration, 25 * 60);

      provider.dispose();
    });
  });
}
