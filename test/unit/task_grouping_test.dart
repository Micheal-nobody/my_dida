import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/utils/task_filter.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_group.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/services/smart_list_membership.dart';
import 'package:my_dida/features/tasks/services/task_grouping_service.dart';

void main() {
  const checklists = [
    ChecklistRef(id: 1, name: '收集箱'),
    ChecklistRef(id: 2, name: '工作'),
  ];

  test('置顶任务只进入最高优先级的已置顶分组', () {
    final pinned = Task(
      name: '置顶且高优先级',
      isPinned: true,
      priority: TaskPriority.high,
    );
    final groups = TaskFilter.groupTasks(
      [pinned],
      ChecklistGroupMode.priority,
      checklists,
    );

    expect(groups.first.key, const PinnedGroupKey());
    expect(groups.first.label, '已置顶');
    expect(groups.first.tasks, [pinned]);
    final high = groups.firstWhere(
      (group) => group.key == const PriorityGroupKey(TaskPriority.high),
    );
    expect(high.label, TaskPriority.high.label);
    expect(high.tasks, isEmpty);
  });

  test('标签分组使用首标签并保留完整空分组集合', () {
    final task = Task(name: '多标签', tags: ['工作', '紧急']);
    final groups = TaskFilter.groupTasks(
      [task],
      ChecklistGroupMode.tag,
      checklists,
      allTags: const ['工作', '紧急', '生活'],
    );

    expect(groups.map((group) => group.label), [
      '已置顶',
      '工作',
      '紧急',
      '生活',
      '无标签',
    ]);
    expect(
      groups.firstWhere((group) => group.key == const TagGroupKey('工作')).tasks,
      [task],
    );
    for (final tag in ['紧急', '生活']) {
      expect(
        groups.firstWhere((group) => group.key == TagGroupKey(tag)).tasks,
        isEmpty,
      );
    }
    expect(
      groups.firstWhere((group) => group.key == const TagGroupKey(null)).tasks,
      isEmpty,
    );
  });

  test('已完成的历史任务进入更早而不是已过期', () {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final done = Task(
      name: '历史完成',
      initialTime: TaskTime(startTime: yesterday),
      isDone: true,
    );
    final undone = Task(
      name: '历史未完成',
      initialTime: TaskTime(startTime: yesterday),
    );
    final groups = TaskFilter.groupTasks(
      [done, undone],
      ChecklistGroupMode.date,
      checklists,
    );

    expect(
      groups
          .firstWhere(
            (group) => group.key == const DateGroupKey(TaskDateBucket.earlier),
          )
          .tasks,
      [done],
    );
    expect(
      groups
          .firstWhere(
            (group) => group.key == const DateGroupKey(TaskDateBucket.overdue),
          )
          .tasks,
      [undone],
    );
  });

  test('相同 key、不同 label 的分组 key 相等', () {
    final first = TaskGroup(
      key: const DateGroupKey(TaskDateBucket.today),
      label: '今天',
    );
    final second = TaskGroup(
      key: const DateGroupKey(TaskDateBucket.today),
      label: '自定义文案',
    );

    expect(first.key, second.key);
    expect(first.key.hashCode, second.key.hashCode);
    expect(first.label, isNot(second.label));
  });

  test('dateOffsetOf 覆盖全部日期桶', () {
    expect(TaskGroupingService.dateOffsetOf(TaskDateBucket.overdue), -1);
    expect(TaskGroupingService.dateOffsetOf(TaskDateBucket.earlier), -1);
    expect(TaskGroupingService.dateOffsetOf(TaskDateBucket.today), 0);
    expect(TaskGroupingService.dateOffsetOf(TaskDateBucket.tomorrow), 1);
    expect(TaskGroupingService.dateOffsetOf(TaskDateBucket.nextSevenDays), 2);
    expect(TaskGroupingService.dateOffsetOf(TaskDateBucket.later), 7);
    expect(TaskGroupingService.dateOffsetOf(TaskDateBucket.none), isNull);
  });

  test('空分组集合与顺序保持', () {
    final groups = TaskFilter.groupTasks(
      const [],
      ChecklistGroupMode.date,
      checklists,
    );

    expect(groups.map((group) => group.label), [
      '已置顶',
      '已过期',
      '更早',
      '今天',
      '明天',
      '最近7天',
      '稍后',
      '无日期',
    ]);
    expect(groups.map((group) => group.key), [
      const PinnedGroupKey(),
      for (final bucket in TaskDateBucket.values) DateGroupKey(bucket),
    ]);
    expect(groups.every((group) => group.tasks.isEmpty), isTrue);
  });
}
