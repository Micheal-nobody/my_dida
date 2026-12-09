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
  Future<void> cancelAllTaskReminders() async {}
  @override
  Future<void> cancelByNotificationId(int notificationId) async {}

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
  test('新建任务直接保存本地墙上时间与全天标记', () async {
    final harness = await TaskTestHarness.create();
    addTearDown(harness.dispose);

    final task = await harness.createTask(
      Task(
        name: '本地任务',
        initialTime: TaskTime(
          startTime: DateTime(2026, 8, 1, 9),
          endTime: DateTime(2026, 8, 1, 10, 30),
        ),
      ),
    );

    expect(task.time.startTime, DateTime(2026, 8, 1, 9));
    expect(task.time.endTime, DateTime(2026, 8, 1, 10, 30));
    expect(task.time.isAllDay, isFalse);

    final allDay = await harness.createTask(
      Task(
        name: '全天任务',
        initialTime: TaskTime(startTime: DateTime(2026, 8, 2), isAllDay: true),
      ),
    );
    expect(allDay.time.isAllDay, isTrue);
    expect(allDay.time.startTime, DateTime(2026, 8, 2));
  });

  test('时间编辑保留真实事件字段，提醒失败时保存排期并返回警告', () async {
    final scheduler = _FailingScheduler();
    final harness = await TaskTestHarness.create(
      taskReminderScheduler: scheduler,
    );
    addTearDown(harness.dispose);
    final completedAt = DateTime(2026, 1, 1);
    final original = await harness.createTask(
      Task(
        name: 'atomic',
        initialCreatedAt: DateTime(2025, 1, 1),
        completedAt: completedAt,
        initialTime: TaskTime(startTime: DateTime(2026, 8, 1, 9)),
        notificationEnabled: true,
        reminderOffsets: const [10],
      ),
    );
    final createdAt = original.createdAt;
    scheduler.fail = true;
    final result = await harness.scheduleService.reschedule(
      original.id,
      TaskSchedule(
        time: TaskTime(startTime: DateTime(2026, 9, 1, 9)),
        repeat: const RepeatPattern.monthly(2),
        notificationEnabled: true,
        reminderOffsets: const [5],
      ),
    );
    expect(result.hasWarnings, isTrue);
    final reloaded = (await harness.taskRepository.selectById(original.id))!;
    expect(reloaded.time.startTime, DateTime(2026, 9, 1, 9));
    expect(reloaded.time.isAllDay, isFalse);
    expect(reloaded.reminderOffsets, [5]);
    expect(reloaded.rrule.toRRuleString(), contains('MONTHLY'));
    expect(reloaded.createdAt, createdAt);
    expect(reloaded.completedAt!, completedAt);
  });

  test('循环任务跳过本次时推进排期并保留任务与提醒', () async {
    final harness = await TaskTestHarness.create();
    addTearDown(harness.dispose);

    final original = await harness.createTask(
      Task(
        name: '循环任务',
        initialTime: TaskTime(startTime: DateTime(2026, 8, 1, 9)),
        rrule: const RepeatPattern.daily(2),
        notificationEnabled: true,
        reminderOffsets: const [10],
      ),
    );

    final result = await harness.scheduleService.skipCurrentOccurrence(
      original.id,
      expectedRevision: original.revision,
    );
    final reloaded = (await harness.taskRepository.selectById(original.id))!;

    expect(result.primaryTaskId, original.id);
    expect(reloaded.time.startTime, DateTime(2026, 8, 3, 9));
    expect(reloaded.isDone, isFalse);
    expect(reloaded.rrule, original.rrule);
    expect(reloaded.reminderOffsets, [10]);
    expect(reloaded.revision, original.revision + 1);
    expect(await harness.taskRepository.selectAll(), hasLength(1));
  });

  test('非循环任务不能跳过本次', () async {
    final harness = await TaskTestHarness.create();
    addTearDown(harness.dispose);

    final task = await harness.createTask(
      Task(
        name: '普通任务',
        initialTime: TaskTime(startTime: DateTime(2026, 8, 1, 9)),
      ),
    );

    await expectLater(
      harness.scheduleService.skipCurrentOccurrence(task.id),
      throwsStateError,
    );
    final reloaded = (await harness.taskRepository.selectById(task.id))!;
    expect(reloaded.time.startTime, task.time.startTime);
    expect(reloaded.revision, task.revision);
  });

  test('复制任务树保留每个任务的本地时间与重复排期', () async {
    final harness = await TaskTestHarness.create();
    addTearDown(harness.dispose);

    final parent = await harness.createTask(
      Task(
        name: '父任务',
        initialTime: TaskTime(
          startTime: DateTime(2026, 8, 1, 9),
          endTime: DateTime(2026, 8, 1, 10, 30),
        ),
        rrule: const RepeatPattern.daily(2),
      ),
    );
    final child = await harness.createTask(
      Task(
        name: '子任务',
        parentTaskId: parent.id,
        initialTime: TaskTime(startTime: DateTime(2026, 8, 2, 14)),
      ),
    );
    final reloadedParent = (await harness.taskRepository.selectById(
      parent.id,
    ))!;
    final reloadedChild = (await harness.taskRepository.selectById(child.id))!;

    final result = await harness.creationService.duplicateTree(
      reloadedParent.id,
    );
    final copiedParent = (await harness.taskRepository.selectById(
      result.primaryTaskId!,
    ))!;
    final copiedChildren = await harness.taskRepository.selectByParentId(
      copiedParent.id,
    );

    expect(copiedParent.time.startTime, reloadedParent.time.startTime);
    expect(copiedParent.time.endTime, reloadedParent.time.endTime);
    expect(copiedParent.time.isAllDay, reloadedParent.time.isAllDay);
    expect(
      copiedParent.rrule.toRRuleString(),
      reloadedParent.rrule.toRRuleString(),
    );
    expect(copiedChildren, hasLength(1));
    expect(copiedChildren.single.time.startTime, reloadedChild.time.startTime);
    expect(copiedChildren.single.time.isAllDay, isFalse);
  });
}
