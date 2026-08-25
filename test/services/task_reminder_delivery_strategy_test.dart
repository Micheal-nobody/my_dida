import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_reminder_plan.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/active_reminder_manager.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';

import '../test_support/task_test_harness.dart';

class _RecordingScheduler implements TaskReminderSchedulerPort {
  int taskScopeClears = 0;
  final scheduled = <TaskReminderPlan>[];

  @override
  Future<void> cancelAllTaskReminders() async => taskScopeClears++;

  @override
  Future<void> cancelByNotificationId(int notificationId) async {}

  @override
  Future<void> cancelByTaskId(int taskId) async {}

  @override
  Future<void> schedule(TaskReminderPlan plan) async => scheduled.add(plan);
}

void main() {
  test('前台清理任务系统通知，后台只重建任务系统通知', () async {
    final scheduler = _RecordingScheduler();
    final harness = await TaskTestHarness.create(
      taskReminderScheduler: scheduler,
    );
    addTearDown(harness.dispose);
    await harness.taskCommands.addTask(
      Task(name: '任务'),
      schedule: TaskSchedule(
        time: TaskTime.fromWallClock(
          startTime: DateTime.now().add(const Duration(hours: 1)),
        ),
        notificationEnabled: true,
        reminderOffsets: const [0],
      ),
    );
    scheduler.scheduled.clear();

    final manager = getIt<ActiveReminderManager>();
    await manager.enterForeground(checkInterval: const Duration(hours: 1));
    expect(scheduler.taskScopeClears, 1);
    expect(scheduler.scheduled, isEmpty);

    await manager.enterBackground();
    expect(scheduler.scheduled, hasLength(1));
  });
}
