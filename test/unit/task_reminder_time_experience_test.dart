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
  test('日历拖拽后的显示位置与提醒使用同一 UTC 瞬间', () async {
    final recorder = _Recorder();
    final service = TaskReminderService(scheduler: recorder);
    final scheduleDomain = TaskScheduleDomain();
    final moved = scheduleDomain.moveToWallTime(
      TaskTime(startTime: DateTime.utc(2026, 7, 30), timezone: 'Asia/Tokyo'),
      DateTime(2026, 8, 1, 9),
    );
    final task = Task(
      name: '拖拽后任务',
      initialTime: moved,
      notificationEnabled: true,
      reminderOffsets: const [30],
    )..id = 5;

    await service.syncReminder(task, now: DateTime.utc(2026));

    expect(moved.startTime, DateTime.utc(2026, 8, 1));
    expect(recorder.plans.single.triggerAt, DateTime.utc(2026, 7, 31, 23, 30));
  });

  test('时间点任务与时间段都以开始时间为基准', () async {
    final recorder = _Recorder();
    final service = TaskReminderService(scheduler: recorder);
    final point = Task(
      name: '时间点',
      initialTime: TaskTime(
        startTime: DateTime.utc(2026, 8, 1, 12),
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

    await service.syncReminder(point, now: DateTime.utc(2026));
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
        startTime: DateTime.utc(2026, 3, 9),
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
