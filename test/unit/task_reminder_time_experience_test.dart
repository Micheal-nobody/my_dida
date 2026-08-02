import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_reminder_plan.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';

class _Recorder implements TaskReminderSchedulerPort {
  final plans = <TaskReminderPlan>[];

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> cancelByTaskId(int taskId) async {}

  @override
  Future<void> schedule(TaskReminderPlan plan) async => plans.add(plan);
}

void main() {
  test('截止任务以截止时间为基准，时间段以开始时间为基准', () async {
    final recorder = _Recorder();
    final service = TaskReminderService(scheduler: recorder);
    final deadline = Task(
      name: '截止',
      initialTime: TaskTime(
        endTime: DateTime.utc(2026, 8, 1, 12),
        timezone: 'America/New_York',
      ),
      notificationEnabled: true,
      reminderOffsets: const [30],
    )..id = 1;
    final range = Task(
      name: '时间段',
      initialTime: TaskTime(
        startTime: DateTime.utc(2026, 8, 2, 9),
        endTime: DateTime.utc(2026, 8, 2, 10),
        timezone: 'Europe/Berlin',
      ),
      notificationEnabled: true,
      reminderOffsets: const [15],
    )..id = 2;

    await service.syncReminder(deadline, now: DateTime.utc(2026));
    await service.syncReminder(range, now: DateTime.utc(2026));
    expect(recorder.plans[0].triggerAt, DateTime.utc(2026, 8, 1, 11, 30));
    expect(recorder.plans[1].triggerAt, DateTime.utc(2026, 8, 2, 8, 45));
  });

  test('全天提醒按任务时区的相对日期和当地时刻解析', () async {
    final recorder = _Recorder();
    final service = TaskReminderService(scheduler: recorder);
    final task = Task(
      name: '全天',
      initialTime: TaskTime(
        endTime: DateTime.utc(2026, 3, 9),
        timezone: 'America/New_York',
        isAllDay: true,
      ),
      notificationEnabled: true,
      allDayReminders: [AllDayReminder(daysBefore: 1, hour: 3, minute: 30)],
    )..id = 3;

    await service.syncReminder(task, now: DateTime.utc(2026));
    expect(recorder.plans.single.triggerAt, DateTime.utc(2026, 3, 8, 7, 30));
  });

  test('无排期任务不产生提醒', () async {
    final recorder = _Recorder();
    final service = TaskReminderService(scheduler: recorder);
    final task = Task(
      name: '无排期',
      initialTime: TaskTime(timezone: 'Europe/Berlin'),
      notificationEnabled: true,
      reminderOffsets: const [0],
    )..id = 4;
    await service.syncReminder(task, now: DateTime.utc(2026));
    expect(recorder.plans, isEmpty);
  });
}
