import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_reminder_plan.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';

class _Recorder implements TaskReminderSchedulerPort {
  final plans = <TaskReminderPlan>[];

  @override
  Future<void> cancelAllTaskReminders() async {}
  @override
  Future<void> cancelByNotificationId(int notificationId) async {}

  @override
  Future<void> cancelByTaskId(int taskId) async {}

  @override
  Future<void> schedule(TaskReminderPlan plan) async => plans.add(plan);
}

void main() {
  test('定时提醒按本地墙上时间减偏移生成', () async {
    final recorder = _Recorder();
    final service = TaskReminderService(scheduler: recorder);
    final task = Task(
      name: '定时任务',
      initialTime: TaskTime(startTime: DateTime(2026, 8, 1, 12)),
      notificationEnabled: true,
      reminderOffsets: const [30],
    )..id = 5;

    await service.syncReminder(task, now: DateTime.utc(2026));

    expect(
      recorder.plans.single.triggerAt,
      DateTime(2026, 8, 1, 11, 30).toUtc(),
    );
  });

  test('时间点与时间段提醒都以本地开始时间为基准', () async {
    final recorder = _Recorder();
    final service = TaskReminderService(scheduler: recorder);
    final point = Task(
      name: '时间点',
      initialTime: TaskTime(startTime: DateTime(2026, 8, 1, 12)),
      notificationEnabled: true,
      reminderOffsets: const [30],
    )..id = 1;
    final range = Task(
      name: '时间段',
      initialTime: TaskTime(
        startTime: DateTime(2026, 8, 2, 9),
        endTime: DateTime(2026, 8, 2, 10),
      ),
      notificationEnabled: true,
      reminderOffsets: const [15],
    )..id = 2;

    await service.syncReminder(point, now: DateTime.utc(2026));
    await service.syncReminder(range, now: DateTime.utc(2026));
    expect(recorder.plans[0].triggerAt, DateTime(2026, 8, 1, 11, 30).toUtc());
    expect(recorder.plans[1].triggerAt, DateTime(2026, 8, 2, 8, 45).toUtc());
  });

  test('全天提醒按本地日期与时分解析', () async {
    final recorder = _Recorder();
    final service = TaskReminderService(scheduler: recorder);
    final task = Task(
      name: '全天',
      initialTime: TaskTime(startTime: DateTime(2026, 3, 9), isAllDay: true),
      notificationEnabled: true,
      allDayReminders: [AllDayReminder(daysBefore: 1, hour: 3, minute: 30)],
    )..id = 3;

    await service.syncReminder(task, now: DateTime.utc(2026));
    expect(
      recorder.plans.single.triggerAt,
      DateTime(2026, 3, 8, 3, 30).toUtc(),
    );
  });

  test('拖拽后的本地时间与提醒使用同一墙上时刻', () async {
    final recorder = _Recorder();
    final service = TaskReminderService(scheduler: recorder);
    final moved = TaskScheduleDomain().moveToWallTime(
      TaskTime(startTime: DateTime(2026, 7, 30)),
      DateTime(2026, 8, 1, 9),
    );
    final task = Task(
      name: '拖拽后任务',
      initialTime: moved,
      notificationEnabled: true,
      reminderOffsets: const [30],
    )..id = 6;

    await service.syncReminder(task, now: DateTime.utc(2026));

    expect(moved.startTime, DateTime.utc(2026, 8, 1, 9));
    expect(
      recorder.plans.single.triggerAt,
      DateTime(2026, 8, 1, 8, 30).toUtc(),
    );
  });

  test('已完成任务不产生提醒', () async {
    final recorder = _Recorder();
    final service = TaskReminderService(scheduler: recorder);
    final task = Task(
      name: '已完成',
      initialTime: TaskTime(startTime: DateTime(2026, 8, 1, 12)),
      notificationEnabled: true,
      reminderOffsets: const [0],
      completedAt: DateTime.utc(2026, 7, 1),
    )..id = 7;

    await service.syncReminder(task, now: DateTime.utc(2026));
    expect(recorder.plans, isEmpty);
  });

  test('无排期任务不产生提醒', () async {
    final recorder = _Recorder();
    final service = TaskReminderService(scheduler: recorder);
    final task = Task(
      name: '无排期',
      initialTime: TaskTime(),
      notificationEnabled: true,
      reminderOffsets: const [0],
    )..id = 4;
    await service.syncReminder(task, now: DateTime.utc(2026));
    expect(recorder.plans, isEmpty);
  });
}
