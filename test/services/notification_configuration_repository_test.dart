import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_notification_configuration.dart';

import '../test_support/task_test_harness.dart';

void main() {
  test('任务提醒配置拥有稳定且彼此隔离的通知 ID', () async {
    final harness = await TaskTestHarness.create();
    addTearDown(harness.dispose);
    final first = await harness.createTask(Task(name: '任务一'));
    final second = await harness.createTask(Task(name: '任务二'));
    final repository = harness.notificationRepository;

    final firstSaved = await repository.replaceTaskConfigurations(first.id, [
      const TaskNotificationConfiguration.timed(offsetMinutes: 15),
      const TaskNotificationConfiguration.timed(offsetMinutes: 30),
    ]);
    final secondSaved = await repository.replaceTaskConfigurations(second.id, [
      const TaskNotificationConfiguration.timed(offsetMinutes: 15),
    ]);

    expect(
      firstSaved.map((item) => item.notificationId),
      everyElement(isPositive),
    );
    expect({
      ...firstSaved.map((item) => item.notificationId),
      secondSaved.single.notificationId,
    }, hasLength(3));

    final unchanged = await repository.replaceTaskConfigurations(
      first.id,
      const [TaskNotificationConfiguration.timed(offsetMinutes: 15)],
    );
    expect(unchanged.single.notificationId, firstSaved.first.notificationId);
    expect(
      await repository.selectById(firstSaved.last.notificationId!),
      isNull,
    );
    expect(
      (await repository.configurationsForTask(second.id)).single.notificationId,
      secondSaved.single.notificationId,
    );
  });

  test('番茄钟与任务从同一通知集合分配 ID', () async {
    final harness = await TaskTestHarness.create();
    addTearDown(harness.dispose);
    final task = await harness.createTask(Task(name: '任务'));
    final repository = harness.notificationRepository;
    final taskConfig = (await repository.replaceTaskConfigurations(
      task.id,
      const [TaskNotificationConfiguration.timed(offsetMinutes: 0)],
    )).single;

    final pomodoro = await repository.getOrCreatePomodoroNotification();
    expect(pomodoro.kind, NotificationKind.pomodoro);
    expect(pomodoro.id, isNot(taskConfig.notificationId));
    expect(
      (await repository.getOrCreatePomodoroNotification()).id,
      pomodoro.id,
    );
  });
}
