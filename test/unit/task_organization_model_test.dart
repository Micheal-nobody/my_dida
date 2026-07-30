import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';

void main() {
  test('TaskTime 拒绝只有开始时间的非法组合', () {
    expect(
      () => TaskTime(startTime: DateTime.utc(2026, 7, 30)),
      throwsArgumentError,
    );
  });

  test('Task 完成状态由 completedAt 派生', () {
    final task = Task(name: '任务', isAllDay: false);
    expect(task.isDone, isFalse);
    task.isDone = true;
    expect(task.completedAt, isNotNull);
    expect(task.completedAt!.isUtc, isTrue);
    task.isDone = false;
    expect(task.completedAt, isNull);
  });

  test('copyWith 保留任务身份与创建时间', () {
    final createdAt = DateTime.utc(2025, 1, 2, 3, 4);
    final task = Task(name: '原任务', isAllDay: false, initialCreatedAt: createdAt)
      ..id = 42;
    final copy = task.copyWith(name: '新名称');
    expect(copy.id, 42);
    expect(copy.createdAt, createdAt);
  });
}
