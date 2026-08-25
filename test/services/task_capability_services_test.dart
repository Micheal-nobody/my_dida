import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/services/task_classification_service.dart';
import 'package:my_dida/features/tasks/services/task_content_service.dart';
import 'package:my_dida/features/tasks/services/task_mutation_support.dart';

import '../test_support/task_test_harness.dart';

void main() {
  late TaskTestHarness harness;

  setUp(() async => harness = await TaskTestHarness.create());
  tearDown(() => harness.dispose());

  test('分类服务按任务 ID 修改优先级并递增 revision', () async {
    final task = Task(name: '任务');
    await harness.taskRepository.addTask(task);
    final service = TaskClassificationService(harness.taskRepository);

    final result = await service.setPriority(task.id, TaskPriority.high);

    expect(
      (await harness.taskRepository.selectById(task.id))!.priority,
      TaskPriority.high,
    );
    expect(result.revisions[task.id], 1);
  });

  test('内容服务拒绝过期 revision，成功修改时返回新 revision', () async {
    final task = Task(name: '旧标题', revision: 3);
    await harness.taskRepository.addTask(task);
    final service = TaskContentService(harness.taskRepository);

    expect(
      () => service.rename(task.id, '新标题', expectedRevision: 2),
      throwsA(isA<TaskRevisionConflict>()),
    );
    final result = await service.rename(task.id, '新标题', expectedRevision: 3);
    expect((await harness.taskRepository.selectById(task.id))!.name, '新标题');
    expect(result.revisions[task.id], 4);
  });

  test('内容服务更新指定检查项且不修改其他项', () async {
    final task = Task(
      name: '任务',
      checkpoints: [
        CheckPoint(name: '第一项'),
        CheckPoint(name: '第二项'),
      ],
    );
    await harness.taskRepository.addTask(task);
    final service = TaskContentService(harness.taskRepository);

    final result = await service.updateCheckpoint(
      task.id,
      1,
      CheckPoint(name: '已更新', isDone: true),
      expectedRevision: 0,
    );

    final saved = (await harness.taskRepository.selectById(task.id))!;
    expect(saved.checkpoints[0].name, '第一项');
    expect(saved.checkpoints[1].name, '已更新');
    expect(saved.checkpoints[1].isDone, isTrue);
    expect(result.revisions[task.id], 1);
  });

  test('内容服务删除首尾检查项并追加新检查项', () async {
    final task = Task(
      name: '任务',
      checkpoints: [
        CheckPoint(name: '第一项'),
        CheckPoint(name: '第二项'),
        CheckPoint(name: '第三项'),
      ],
    );
    await harness.taskRepository.addTask(task);
    final service = TaskContentService(harness.taskRepository);

    await service.removeCheckpoint(task.id, 0);
    await service.removeCheckpoint(task.id, 1);
    await service.appendCheckpoint(task.id, CheckPoint(name: '新增项'));

    final saved = (await harness.taskRepository.selectById(task.id))!;
    expect(saved.checkpoints.map((item) => item.name), ['第二项', '新增项']);
  });

  test('内容服务提交检查项并在同一次保存中追加空检查项', () async {
    final task = Task(
      name: '任务',
      checkpoints: [CheckPoint(name: '旧内容')],
    );
    await harness.taskRepository.addTask(task);
    final service = TaskContentService(harness.taskRepository);

    final result = await service.submitCheckpointAndAppend(
      task.id,
      0,
      CheckPoint(name: '新内容'),
    );

    final saved = (await harness.taskRepository.selectById(task.id))!;
    expect(saved.checkpoints.map((item) => item.name), ['新内容', '']);
    expect(result.revisions[task.id], 1);
  });

  test('内容服务遇到越界检查项索引时不保存', () async {
    final task = Task(
      name: '任务',
      checkpoints: [CheckPoint(name: '保留内容')],
    );
    await harness.taskRepository.addTask(task);
    final service = TaskContentService(harness.taskRepository);

    await expectLater(
      service.updateCheckpoint(task.id, 1, CheckPoint(name: '错误更新')),
      throwsRangeError,
    );
    await expectLater(service.removeCheckpoint(task.id, -1), throwsRangeError);

    final saved = (await harness.taskRepository.selectById(task.id))!;
    expect(saved.checkpoints.single.name, '保留内容');
    expect(saved.revision, 0);
  });

  test('检查项深接口拒绝过期 revision', () async {
    final task = Task(
      name: '任务',
      revision: 2,
      checkpoints: [CheckPoint(name: '原内容')],
    );
    await harness.taskRepository.addTask(task);
    final service = TaskContentService(harness.taskRepository);

    await expectLater(
      service.removeCheckpoint(task.id, 0, expectedRevision: 1),
      throwsA(isA<TaskRevisionConflict>()),
    );
  });
}
