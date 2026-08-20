import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';

import '../test_support/task_test_harness.dart';

void main() {
  late TaskTestHarness harness;

  setUp(() async {
    harness = await TaskTestHarness.create();
  });

  tearDown(() => harness.dispose());

  test('删除和恢复父任务会原子处理同批任务树', () async {
    final provider = harness.createPageProvider();
    addTearDown(provider.dispose);
    final parent = await harness.createTask(
      Task(name: '父任务', initialTime: TaskTime(isAllDay: true)),
    );
    final child = await harness.createTask(
      Task(
        name: '子任务',
        initialTime: TaskTime(isAllDay: true),
        parentTaskId: parent.id,
      ),
    );

    final result = await provider.deleteTask(parent);
    final deletedParent = await harness.taskRepository.selectById(parent.id);
    final deletedChild = await harness.taskRepository.selectById(child.id);

    expect(result.affectedTaskIds, containsAll([parent.id, child.id]));
    expect(deletedParent!.deletedAt, isNotNull);
    expect(deletedChild!.deletedAt, deletedParent.deletedAt);
    expect(await harness.taskRepository.getAllData(), isEmpty);

    await harness.trashService.restore(deletedParent.id);
    expect(
      (await harness.taskRepository.selectById(parent.id))!.deletedAt,
      isNull,
    );
    expect(
      (await harness.taskRepository.selectById(child.id))!.deletedAt,
      isNull,
    );
  });

  test('恢复父任务不会复活此前单独删除的子任务', () async {
    final provider = harness.createPageProvider();
    addTearDown(provider.dispose);
    final parent = await harness.createTask(
      Task(name: '父任务', initialTime: TaskTime(isAllDay: true)),
    );
    final child = await harness.createTask(
      Task(
        name: '子任务',
        initialTime: TaskTime(isAllDay: true),
        parentTaskId: parent.id,
      ),
    );

    await provider.deleteTask(child);
    final childMarker = (await harness.taskRepository.selectById(
      child.id,
    ))!.deletedAt;
    await provider.deleteTask(parent);
    final deletedParent = await harness.taskRepository.selectById(parent.id);

    await harness.trashService.restore(deletedParent!.id);
    expect(
      (await harness.taskRepository.selectById(parent.id))!.deletedAt,
      isNull,
    );
    expect(
      (await harness.taskRepository.selectById(child.id))!.deletedAt,
      childMarker,
    );
  });

  test('恢复时原清单不存在则回到收集箱', () async {
    final provider = harness.createPageProvider(
      checklistId: 99,
      checklistName: '旧清单',
    );
    addTearDown(provider.dispose);
    final task = await harness.createTask(
      Task(
        name: '待恢复任务',
        initialTime: TaskTime(isAllDay: true),
        checklistId: 99,
      ),
    );

    await provider.deleteTask(task);
    final deleted = await harness.taskRepository.selectById(task.id);
    await harness.trashService.restore(deleted!.id);

    expect((await harness.taskRepository.selectById(task.id))!.checklistId, 1);
  });

  test('垃圾箱内再次删除会永久移除任务树', () async {
    final normalProvider = harness.createPageProvider();
    addTearDown(normalProvider.dispose);
    final task = await harness.createTask(
      Task(name: '永久删除', initialTime: TaskTime(isAllDay: true)),
    );
    await normalProvider.deleteTask(task);
    final deleted = await harness.taskRepository.selectById(task.id);

    final trashProvider = harness.createPageProvider(
      checklistId: -6,
      checklistName: '垃圾箱',
    );
    addTearDown(trashProvider.dispose);
    await trashProvider.deleteTask(deleted!);

    expect(await harness.taskRepository.selectById(task.id), isNull);
  });
}
