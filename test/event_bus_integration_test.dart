import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/events/event_bus.dart';
import 'package:my_dida/features/checklist/events/checklist_events.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_reminder_plan.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_event_listener.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';

class _NoopScheduler implements TaskReminderSchedulerPort {
  @override
  Future<void> cancelAllTaskReminders() async {}
  @override
  Future<void> cancelByNotificationId(int notificationId) async {}

  @override
  Future<void> cancelByTaskId(int taskId) async {}

  @override
  Future<void> schedule(TaskReminderPlan plan) async {}
}

void main() {
  late Directory tempDir;
  late Isar isar;
  late TaskEventListener listener;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await getIt.reset();
    tempDir = await Directory.systemTemp.createTemp('event_bus_test_');
    isar = await Isar.open(
      [TaskSchema, ChecklistSchema],
      directory: tempDir.path,
      name: 'event_bus_${DateTime.now().microsecondsSinceEpoch}',
    );
    getIt
      ..registerSingleton<Isar>(isar)
      ..registerSingleton<EventBus>(EventBus())
      ..registerSingleton<TaskRepository>(TaskRepository())
      ..registerSingleton<ChecklistRepository>(ChecklistRepository())
      ..registerSingleton<TaskReminderSchedulerPort>(_NoopScheduler())
      ..registerSingleton<TaskReminderService>(
        TaskReminderService(scheduler: getIt<TaskReminderSchedulerPort>()),
      );
    listener = TaskEventListener();
  });

  tearDown(() async {
    listener.dispose();
    await getIt.reset();
    await isar.close(deleteFromDisk: true);
    tempDir.deleteSync(recursive: true);
  });

  test('删除清单事件只把正常任务移到收集箱', () async {
    final active = Task(
      name: 'active',
      initialTime: TaskTime(isAllDay: true),
      checklistId: 2,
    );
    final trashed = Task(
      name: 'trashed',
      initialTime: TaskTime(isAllDay: true),
      checklistId: 2,
      deletedAt: DateTime(2026),
    );
    await isar.writeTxn(() async => isar.tasks.putAll([active, trashed]));

    getIt<EventBus>().fire(ChecklistDeletedEvent(checklistId: 2));
    await expectLater(isar.tasks.watchLazy().first, completes);

    expect((await isar.tasks.get(active.id))!.checklistId, 1);
    expect((await isar.tasks.get(trashed.id))!.checklistId, 2);
  });
}
