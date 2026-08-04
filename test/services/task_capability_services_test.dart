import 'package:flutter_test/flutter_test.dart';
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
}
