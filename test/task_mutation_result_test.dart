import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';

void main() {
  test('任务副本保留 revision，序列化也记录 revision', () {
    final task = Task(name: '任务', revision: 7)..id = 42;

    expect(task.copyWith().revision, 7);
    expect(task.toJson()['revision'], 7);
    expect(Task.fromJson(task.toJson()).revision, 7);
  });

  test('变更结果只携带任务标识、revision、警告和撤销信息', () {
    final result = TaskMutationResult(
      primaryTaskId: 42,
      revisions: {42: 8, 43: 3},
      warnings: [
        TaskMutationWarning(
          type: TaskMutationWarningType.reminderSync,
          message: '提醒同步失败',
        ),
      ],
      undo: TaskMutationUndo(kind: 'complete', taskIds: [42, 43]),
    );

    expect(result.primaryTaskId, 42);
    expect(result.revisions[42], 8);
    expect(result.affectedTaskIds, {42, 43});
    expect(result.undo?.kind, 'complete');
  });
}
