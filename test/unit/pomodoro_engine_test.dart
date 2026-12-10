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
import 'package:my_dida/features/pomodoro/models/pomodoro_session_state.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_ticker.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_record_repository.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_repository.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_engine.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/notification_service.dart';
import 'package:my_dida/features/tasks/services/task_notification_navigation_service.dart';

/// 轮询读取，直到满足条件或超时，用于等待异步事件处理落盘。
Future<T> poll<T>(
  Future<T> Function() read,
  bool Function(T) check, {
  Duration timeout = const Duration(seconds: 2),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    final value = await read();
    if (check(value)) return value;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  return await read();
}

PomodoroEngineImpl createEngine({PomodoroTicker? ticker}) => PomodoroEngineImpl.dependencies(
  pomodoroRecordRepository: getIt<PomodoroRecordRepository>(),
  pomodoroRepository: getIt<PomodoroRepository>(),
  eventBus: getIt<EventBus>(),
  notificationService: getIt<NotificationService>(),
  checklistRepository: getIt<ChecklistRepository>(),
  isar: getIt<Isar>(),
  ticker: ticker,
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
        PomodoroSessionStateSchema,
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

    test('专注不足 5 分钟放弃时不保存记录', () async {
      final recordRepo = getIt<PomodoroRecordRepository>();
      final engine = createEngine();
      await engine.initialization;

      engine.start();
      await engine.abandon();

      // 等待异步事件处理结束
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final records = await recordRepo.selectAll();
      expect(records.isEmpty, true);

      engine.dispose();
    });

    test('专注满 5 分钟放弃时保存未完成记录', () async {
      final recordRepo = getIt<PomodoroRecordRepository>();
      DateTime mockTime = DateTime(2026, 6, 19, 10);
      final engine = createEngine(
        ticker: PomodoroTicker(currentTimeProvider: () => mockTime),
      );
      await engine.initialization;

      engine.start();
      mockTime = mockTime.add(const Duration(minutes: 6));
      await engine.abandon();

      final records = await poll(
        recordRepo.selectAll,
        (list) => list.isNotEmpty,
      );
      expect(records.length, 1);
      expect(records.first.isCompleted, false);
      expect(records.first.durationMinutes, 6);
      expect(engine.status, PomodoroStatus.idle);

      engine.dispose();
    });

    test('提前结束专注保存成功记录并回到准备专注', () async {
      final recordRepo = getIt<PomodoroRecordRepository>();
      DateTime mockTime = DateTime(2026, 6, 19, 10);
      final engine = createEngine(
        ticker: PomodoroTicker(currentTimeProvider: () => mockTime),
      );
      await engine.initialization;

      engine.start();
      mockTime = mockTime.add(const Duration(minutes: 6));
      engine.finishFocusEarly();

      final records = await poll(
        recordRepo.selectAll,
        (list) => list.isNotEmpty,
      );
      expect(records.length, 1);
      expect(records.first.isCompleted, true);
      expect(records.first.durationMinutes, 6);
      expect(engine.status, PomodoroStatus.idle);
      expect(engine.completedPomodoroCount, 1);
      expect(engine.awaitingNextPhase, false);
      expect(engine.duration, 25 * 60);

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

  group('PomodoroEngineImpl 会话持久化与冷启动恢复', () {
    test('暂停中的会话跨实例恢复', () async {
      final isar = getIt<Isar>();
      await isar.writeTxn(() async {
        await isar.pomodoroSessionStates.put(
          PomodoroSessionState(
            statusIndex: PomodoroStatus.focus.index,
            isRunning: true,
            isPaused: true,
            remainingSeconds: 600,
            totalSeconds: 1500,
            completedPomodoroCount: 1,
          ),
        );
      });

      final engine = createEngine();
      await engine.initialization;

      expect(engine.status, PomodoroStatus.focus);
      expect(engine.isRunning, true);
      expect(engine.isPaused, true);
      expect(engine.duration, 600);
      expect(engine.totalDuration, 1500);
      expect(engine.completedPomodoroCount, 1);

      engine.dispose();
    });

    test('运行中的会话按墙上时间补时且未跨阶段', () async {
      final isar = getIt<Isar>();
      final startTime = DateTime.now().subtract(const Duration(seconds: 10));
      await isar.writeTxn(() async {
        await isar.pomodoroSessionStates.put(
          PomodoroSessionState(
            statusIndex: PomodoroStatus.focus.index,
            isRunning: true,
            isPaused: false,
            totalSeconds: 1500,
            startTime: startTime,
          ),
        );
      });

      final engine = createEngine();
      await engine.initialization;

      expect(engine.status, PomodoroStatus.focus);
      expect(engine.isRunning, true);
      expect(engine.isPaused, false);
      // 剩余 = 1500 - 10 = 1490，允许 1 秒级实时滴答误差
      expect(engine.duration, lessThanOrEqualTo(1490));
      expect(engine.duration, greaterThan(1400));

      engine.dispose();
    });

    test('运行中且已越过阶段终点则触发完整完成流程', () async {
      final isar = getIt<Isar>();
      final recordRepo = getIt<PomodoroRecordRepository>();
      // 25 分钟专注，但开启时间是 30 分钟前 → 冷启动时应已完成
      final startTime = DateTime.now().subtract(const Duration(minutes: 30));
      await isar.writeTxn(() async {
        await isar.pomodoroSessionStates.put(
          PomodoroSessionState(
            statusIndex: PomodoroStatus.focus.index,
            isRunning: true,
            isPaused: false,
            totalSeconds: 25 * 60,
            startTime: startTime,
          ),
        );
      });

      final engine = createEngine();
      await engine.initialization;
      await engine.persistFuture;

      // 等待异步完成事件处理（落库）结束
      final records = await poll(
        () => recordRepo.selectAll(),
        (list) => list.isNotEmpty,
      );

      expect(engine.status, PomodoroStatus.shortBreak);
      expect(engine.awaitingNextPhase, true);
      expect(engine.isRunning, false);
      expect(records.length, 1);
      expect(records.first.isCompleted, true);
      expect(records.first.durationMinutes, 25);

      engine.dispose();
    });

    test('恢复关联的自定义番茄钟与已完成计数', () async {
      final isar = getIt<Isar>();
      await isar.writeTxn(() async {
        await isar.pomodoros.put(
          Pomodoro(name: '阅读', focusMinutes: 40)..id = 100,
        );
      });
      await isar.writeTxn(() async {
        await isar.pomodoroSessionStates.put(
          PomodoroSessionState(
            statusIndex: PomodoroStatus.focus.index,
            isRunning: true,
            isPaused: true,
            totalSeconds: 40 * 60,
            remainingSeconds: 20 * 60,
            activePomodoroId: 100,
            focusMinutes: 40,
            completedPomodoroCount: 2,
          ),
        );
      });

      final engine = createEngine();
      await engine.initialization;

      expect(engine.activePomodoro?.id, 100);
      expect(engine.focusMinutes, 40);
      expect(engine.completedPomodoroCount, 2);
      expect(engine.duration, 20 * 60);

      engine.dispose();
    });

    test('会话回到彻底空闲时清除持久化快照', () async {
      final isar = getIt<Isar>();
      final engine = createEngine();
      await engine.initialization;

      engine.start();
      await engine.persistFuture;
      expect(await isar.pomodoroSessionStates.get(1), isNotNull);

      await engine.abandon();
      // abandon 的完成事件处理是异步的，轮询等待快照被删除
      final cleared = await poll(
        () => isar.pomodoroSessionStates.get(1),
        (state) => state == null,
      );
      expect(cleared, isNull);

      engine.dispose();
    });
  });
}
