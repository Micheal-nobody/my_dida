import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';

void main() {
  test('任务副本保留 revision，序列化也记录 revision', () {
    final task = Task(name: '任务', revision: 7)..id = 42;

    expect(task.copyWith().revision, 7);
    expect(task.toJson()['revision'], 7);
    expect(Task.fromJson(task.toJson()).revision, 7);
  });

  test('任务时间仅通过嵌套 time 序列化并可往返恢复', () {
    final task = Task(
      name: '时间段任务',
      initialTime: TaskTime(
        startTime: DateTime(2026, 8, 20, 8),
        endTime: DateTime(2026, 8, 20, 9),
      ),
    );

    final json = task.toJson();
    final timeJson = json['time'] as Map<String, dynamic>;
    final restored = Task.fromJson(json);

    expect(json, isNot(contains('startTime')));
    expect(json, isNot(contains('endTime')));
    expect(timeJson.keys, containsAll(['startTime', 'endTime', 'isAllDay']));
    expect(timeJson, isNot(contains('timezone')));
    expect(timeJson, isNot(contains('isFloating')));
    expect(restored.time.startTime, task.time.startTime);
    expect(restored.time.endTime, task.time.endTime);
    expect(restored.time.isAllDay, isFalse);
  });

  test('旧 JSON 带 timezone 与 isFloating 字段仍可读取本地时间', () {
    final restored = Task.fromJson({
      'name': '旧格式',
      'time': {
        'startTime': DateTime(2026, 8, 20, 8).toIso8601String(),
        'endTime': DateTime(2026, 8, 20, 9).toIso8601String(),
        'isAllDay': false,
        'timezone': 'Asia/Shanghai',
        'isFloating': true,
      },
    });

    expect(restored.time.scheduleKind, TaskScheduleKind.range);
    expect(restored.time.startTime, DateTime.utc(2026, 8, 20, 8));
    expect(restored.time.endTime, DateTime.utc(2026, 8, 20, 9));
    expect(restored.time.isAllDay, isFalse);
  });

  test('任务 JSON 不再读取顶层旧时间字段', () {
    final restored = Task.fromJson({
      'name': '旧格式',
      'startTime': DateTime.utc(2026, 8, 20, 8).toIso8601String(),
      'endTime': DateTime.utc(2026, 8, 20, 9).toIso8601String(),
      'isAllDay': true,
    });

    expect(restored.time.scheduleKind, TaskScheduleKind.unscheduled);
    expect(restored.time.isAllDay, isFalse);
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
