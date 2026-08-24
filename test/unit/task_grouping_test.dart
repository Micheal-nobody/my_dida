import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/utils/task_filter.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';

void main() {
  const checklists = [
    ChecklistVO(id: 1, name: '收集箱'),
    ChecklistVO(id: 2, name: '工作'),
  ];

  test('置顶任务只进入最高优先级的已置顶分组', () {
    final pinned = Task(
      name: '置顶且高优先级',
      isPinned: true,
      priority: TaskPriority.high,
    );
    final grouped = TaskFilter.groupTasks(
      [pinned],
      ChecklistGroupMode.priority,
      checklists,
    );

    expect(grouped.keys.first, '已置顶');
    expect(grouped['已置顶'], [pinned]);
    expect(grouped[TaskPriority.high.label], isEmpty);
  });

  test('标签分组使用首标签并保留完整空分组集合', () {
    final task = Task(name: '多标签', tags: ['工作', '紧急']);
    final grouped = TaskFilter.groupTasks(
      [task],
      ChecklistGroupMode.tag,
      checklists,
      allTags: const ['工作', '紧急', '生活'],
    );

    expect(grouped['工作'], [task]);
    expect(grouped['紧急'], isEmpty);
    expect(grouped['生活'], isEmpty);
    expect(grouped['无标签'], isEmpty);
  });

  test('已完成的历史任务进入更早而不是已过期', () {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final done = Task(
      name: '历史完成',
      initialTime: TaskTime.fromWallClock(startTime: yesterday),
      isDone: true,
    );
    final undone = Task(
      name: '历史未完成',
      initialTime: TaskTime.fromWallClock(startTime: yesterday),
    );
    final grouped = TaskFilter.groupTasks(
      [done, undone],
      ChecklistGroupMode.date,
      checklists,
    );

    expect(grouped['更早'], [done]);
    expect(grouped['已过期'], [undone]);
  });
}
