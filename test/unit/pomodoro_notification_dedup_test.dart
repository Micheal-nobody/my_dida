import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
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

/// 覆盖所有通知相关方法，避免触碰平台通道，并记录调用供断言。
class _RecordingNotificationService extends NotificationService {
  _RecordingNotificationService()
    : super(plugin: FlutterLocalNotificationsPlugin());

  final List<String> shownTitles = [];
  final List<int> cancelledIds = [];
  final List<String> scheduledTitles = [];

  @override
  Future<bool> ensureNotificationPermission() async => true;

  @override
  Future<AndroidScheduleMode> resolveScheduleMode() async =>
      AndroidScheduleMode.exactAllowWhileIdle;

  @override
  Future<void> scheduleNotification({
    required int id,
    required String title,
    String? body,
    required DateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    String? payload,
  }) async {
    scheduledTitles.add(title);
  }

  @override
  Future<void> showNotification({
    required int id,
    required String title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {
    shownTitles.add(title);
  }

  @override
  Future<void> cancelNotification({required int id, String? tag}) async {
    cancelledIds.add(id);
  }
}

Future<T> _poll<T>(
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

PomodoroEngineImpl _createEngine({
  required NotificationService notificationService,
  PomodoroTicker? ticker,
}) => PomodoroEngineImpl.dependencies(
  pomodoroRecordRepository: getIt<PomodoroRecordRepository>(),
  pomodoroRepository: getIt<PomodoroRepository>(),
  eventBus: getIt<EventBus>(),
  notificationService: notificationService,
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
      'my_dida_pomodoro_notif_test_',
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
      name: 'pomodoro_notif_test_${DateTime.now().microsecondsSinceEpoch}',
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
      ..registerSingleton<PomodoroRepository>(PomodoroRepository());
  });

  tearDown(() async {
    await getIt.reset();
    await isar.close(deleteFromDisk: true);
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('番茄钟通知去重', () {
    test('前台开启不注册定时通知，自然完成只发一条即时提醒', () async {
      final notif = _RecordingNotificationService();
      getIt.registerSingleton<NotificationService>(notif);

      final ticker = PomodoroTicker(focusMinutes: 1);
      final engine = _createEngine(notificationService: notif, ticker: ticker);
      await engine.initialization;

      engine.start();
      // 前台不应注册 zonedSchedule 定时通知。
      expect(notif.scheduledTitles, isEmpty);

      // 直接驱动 ticker 走完剩余时长（不经过 _performTick，故非 catch-up），
      // 仅应触发一次即时提醒。
      ticker.tick(60);

      await _poll(() async => notif.shownTitles, (list) => list.isNotEmpty);
      expect(notif.shownTitles, ['专注完成！']);
      // 全程仍未注册定时通知，确保无重复来源。
      expect(notif.scheduledTitles, isEmpty);

      engine.dispose();
    });

    test('切到后台为剩余时长注册定时提醒，回前台取消并补时不补发', () async {
      final notif = _RecordingNotificationService();
      getIt.registerSingleton<NotificationService>(notif);

      final engine = _createEngine(notificationService: notif);
      await engine.initialization;

      engine.start();
      engine.didChangeAppLifecycleState(AppLifecycleState.paused);

      await _poll(() async => notif.scheduledTitles, (list) => list.isNotEmpty);
      expect(notif.scheduledTitles, ['专注完成！']);

      // 模拟后台经过 10 秒后回前台：取消定时提醒并按墙上时间补时，
      // 未跨阶段，不应触发任何即时提醒。
      engine.lastTickTimeForTesting = DateTime.now().subtract(
        const Duration(seconds: 10),
      );
      engine.didChangeAppLifecycleState(AppLifecycleState.resumed);

      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(engine.duration, 25 * 60 - 10);
      expect(notif.shownTitles, isEmpty);
      expect(notif.cancelledIds, isNotEmpty);

      engine.dispose();
    });

    test('后台补时跨越阶段终点时不重复发即时提醒', () async {
      final notif = _RecordingNotificationService();
      getIt.registerSingleton<NotificationService>(notif);

      final engine = _createEngine(notificationService: notif);
      await engine.initialization;

      engine.start();
      engine.didChangeAppLifecycleState(AppLifecycleState.paused);
      await _poll(() async => notif.scheduledTitles, (list) => list.isNotEmpty);

      // 后台经过 30 分钟（超过 25 分钟专注），回前台补时应完成专注并流转短休，
      // 但因属于 catch-up，不再补发即时提醒（后台定时提醒已负责提示）。
      engine.lastTickTimeForTesting = DateTime.now().subtract(
        const Duration(minutes: 30),
      );
      engine.didChangeAppLifecycleState(AppLifecycleState.resumed);

      await _poll(
        () async => engine.status,
        (status) => status == PomodoroStatus.shortBreak,
      );
      expect(engine.status, PomodoroStatus.shortBreak);
      expect(engine.isRunning, false);
      expect(notif.shownTitles, isEmpty);

      engine.dispose();
    });

    test('前台暂停/继续均不注册定时通知', () async {
      final notif = _RecordingNotificationService();
      getIt.registerSingleton<NotificationService>(notif);

      final engine = _createEngine(notificationService: notif);
      await engine.initialization;

      engine
        ..start()
        ..pause()
        ..resume();

      expect(notif.scheduledTitles, isEmpty);
      expect(notif.shownTitles, isEmpty);

      engine.dispose();
    });
  });
}
