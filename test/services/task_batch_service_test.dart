import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';

import '../test_support/task_test_harness.dart';

void main() {
  late TaskTestHarness harness;

  setUp(() async => harness = await TaskTestHarness.create());
  tearDown(() => harness.dispose());

  test('批量修改日期保留时刻、全天属性、重复规则和提醒，并支持无日期任务', () async {
    final timed = await harness.createTask(
      Task(
        name: '定时任务',
        initialTime: TaskTime(
          startTime: DateTime(2026, 3, 30, 9, 15),
          endTime: DateTime(2026, 4, 1, 10, 45),
        ),
        rrule: const RepeatPattern.daily(),
        notificationEnabled: true,
        reminderOffsets: const [15],
      ),
    );
    final allDay = await harness.createTask(
      Task(
        name: '全天任务',
        initialTime: TaskTime(startTime: DateTime(2026, 3, 30), isAllDay: true),
      ),
    );
    final unscheduled = await harness.createTask(Task(name: '无日期任务'));

    await harness.batchService.changeDate([
      timed,
      allDay,
      unscheduled,
    ], DateTime(2026, 5, 2));

    final savedTimed = (await harness.taskRepository.selectById(timed.id))!;
    expect(savedTimed.startTime, DateTime(2026, 5, 2, 9, 15));
    expect(savedTimed.endTime, DateTime(2026, 5, 4, 10, 45));
    expect(savedTimed.isAllDay, isFalse);
    expect(savedTimed.rruleString, timed.rruleString);
    expect(
      (await harness.notificationRepository.configurationsForTask(
        timed.id,
      )).single.offsetMinutes,
      15,
    );

    final savedAllDay = (await harness.taskRepository.selectById(allDay.id))!;
    expect(savedAllDay.startTime, DateTime(2026, 5, 2));
    expect(savedAllDay.isAllDay, isTrue);

    final savedUnscheduled = (await harness.taskRepository.selectById(
      unscheduled.id,
    ))!;
    expect(savedUnscheduled.startTime, DateTime(2026, 5, 2));
    expect(savedUnscheduled.isAllDay, isTrue);
  });

  test('批量修改优先级并统一替换全部所选任务标签', () async {
    final first = await harness.createTask(
      Task(name: '第一项', tags: const ['旧标签一']),
    );
    final second = await harness.createTask(
      Task(name: '第二项', tags: const ['旧标签二']),
    );

    await harness.batchService.setPriority([first, second], TaskPriority.high);
    final updated = await harness.taskRepository.selectByIds([
      first.id,
      second.id,
    ]);
    await harness.batchService.replaceTags(updated, const ['工作', '重点']);

    final saved = await harness.taskRepository.selectByIds([
      first.id,
      second.id,
    ]);
    expect(saved.map((task) => task.priority), [
      TaskPriority.high,
      TaskPriority.high,
    ]);
    expect(saved.map((task) => task.tags), [
      ['工作', '重点'],
      ['工作', '重点'],
    ]);
  });

  test('批量移动清单时父子任务只移动一次并保留层级', () async {
    final parent = Task(name: '父任务', checklistId: 41);
    await harness.taskRepository.addTask(parent);
    final child = Task(name: '子任务', checklistId: 41, parentTaskId: parent.id);
    final sibling = Task(name: '独立任务', checklistId: 41);
    await harness.taskRepository.insertAll([child, sibling]);

    await harness.batchService.moveToChecklist([
      child,
      parent,
      sibling,
    ], targetChecklistId: 42);

    final savedParent = (await harness.taskRepository.selectById(parent.id))!;
    final savedChild = (await harness.taskRepository.selectById(child.id))!;
    final savedSibling = (await harness.taskRepository.selectById(sibling.id))!;
    expect(savedParent.checklistId, 42);
    expect(savedChild.checklistId, 42);
    expect(savedChild.parentTaskId, parent.id);
    expect(savedChild.revision, 1);
    expect(savedSibling.checklistId, 42);
  });

  test('批量删除父子任务时先去重，普通删除入垃圾桶且可永久删除', () async {
    final parent = Task(name: '父任务');
    await harness.taskRepository.addTask(parent);
    final child = Task(name: '子任务', parentTaskId: parent.id);
    await harness.taskRepository.addTask(child);

    await harness.batchService.delete([child, parent], permanently: false);
    final trashedParent = (await harness.taskRepository.selectById(parent.id))!;
    final trashedChild = (await harness.taskRepository.selectById(child.id))!;
    expect(trashedParent.deletedAt, isNotNull);
    expect(trashedChild.deletedAt, isNotNull);
    expect(trashedChild.parentTaskId, parent.id);

    await harness.batchService.delete([
      trashedChild,
      trashedParent,
    ], permanently: true);
    expect(await harness.taskRepository.selectById(parent.id), isNull);
    expect(await harness.taskRepository.selectById(child.id), isNull);
  });
}
