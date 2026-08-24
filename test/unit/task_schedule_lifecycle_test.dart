import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_reminder_plan.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';

import '../test_support/task_test_harness.dart';

class _FailingScheduler implements TaskReminderSchedulerPort {
  bool fail = false;

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> cancelByTaskId(int taskId) async {
    if (fail) throw StateError('cancel failed');
  }

  @override
  Future<void> schedule(TaskReminderPlan plan) async {
    if (fail) throw StateError('schedule failed');
  }
}

void main() {
  test('新任务采用当前默认时区，默认变化不修改已有任务', () async {
    var timezone = 'Europe/Berlin';
    final harness = await TaskTestHarness.create(
      defaultTaskTimezone: () async => timezone,
    );
    addTearDown(harness.dispose);
    final first = await harness.createTask(Task(name: 'first'));
    timezone = 'America/New_York';
    final second = await harness.createTask(Task(name: 'second'));
    expect(first.time.timezone, 'Europe/Berlin');
    expect(second.time.timezone, 'America/New_York');
    expect(
      (await harness.taskRepository.selectById(first.id))!.time.timezone,
      'Europe/Berlin',
    );
  });

  test('时间编辑保留真实事件字段，提醒失败时保存排期并返回警告', () async {
    final scheduler = _FailingScheduler();
    final harness = await TaskTestHarness.create(
      taskReminderScheduler: scheduler,
    );
    addTearDown(harness.dispose);
    final completedAt = DateTime.utc(2026, 1, 1);
    final original = await harness.createTask(
      Task(
        name: 'atomic',
        initialCreatedAt: DateTime.utc(2025, 1, 1),
        completedAt: completedAt,
        initialTime: TaskTime(
          startTime: DateTime.utc(2026, 8, 1, 9),
          timezone: 'Europe/Berlin',
        ),
        notificationEnabled: true,
        reminderOffsets: const [10],
      ),
    );
    final createdAt = original.createdAt;
    scheduler.fail = true;
    final result = await harness.scheduleService.reschedule(
      original.id,
      TaskSchedule(
        time: TaskTime(
          startTime: DateTime.utc(2026, 9, 1, 9),
          timezone: 'America/New_York',
        ),
        repeat: const RepeatPattern.monthly(2),
        notificationEnabled: true,
        reminderOffsets: const [5],
      ),
    );
    expect(result.hasWarnings, isTrue);
    final reloaded = (await harness.taskRepository.selectById(original.id))!;
    expect(reloaded.time.timezone, 'America/New_York');
    expect(reloaded.time.startTime!.toUtc(), DateTime.utc(2026, 9, 1, 9));
    expect(reloaded.reminderOffsets, [5]);
    expect(reloaded.createdAt.toUtc(), createdAt.toUtc());
    expect(reloaded.completedAt!.toUtc(), completedAt);
  });

  test('新建任务会应用全局浮动时间设置', () async {
    final harness = await TaskTestHarness.create(
      defaultTaskTimezone: () async => 'Asia/Shanghai',
      useFloatingTaskTime: () async => true,
    );
    addTearDown(harness.dispose);

    final task = await harness.createTask(
      Task(
        name: 'floating',
        initialTime: TaskTime(startTime: DateTime.utc(2026, 7, 30, 9)),
      ),
    );

    expect(task.time.timezone, 'Asia/Shanghai');
    expect(task.time.isFloating, isTrue);
    expect(task.time.startTime, DateTime.utc(2026, 7, 30, 9));
  });
}
