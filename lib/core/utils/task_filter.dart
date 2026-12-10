import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_group.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/services/smart_list_membership.dart';

extension TaskFilters on List<Task> {
  List<Task> filterByPriority(TaskPriority priority) =>
      where((t) => t.priority == priority).toList();

  List<Task> filterByIsDone(bool doFilter) =>
      doFilter ? where((t) => !t.isDone).toList() : this;

  List<Task> filterByChecklistIds({
    required bool isCustomMode,
    required List<int> visibleChecklistIds,
  }) {
    if (!isCustomMode) return this;
    return where((t) => visibleChecklistIds.contains(t.checklistId)).toList();
  }
}

class TaskFilter {
  static List<Task> sortTasks(List<Task> tasks, ChecklistSortMode sortBy) {
    tasks.sort(sortBy.comparator);
    return tasks;
  }

  static List<TaskGroup> groupTasks(
    List<Task> tasks,
    ChecklistGroupMode groupBy,
    List<ChecklistRef> allChecklists, {
    List<String> allTags = const [],
  }) {
    final pinned = TaskGroup(key: const PinnedGroupKey(), label: '已置顶');
    final regularTasks = <Task>[];
    for (final task in tasks) {
      (task.isPinned ? pinned.tasks : regularTasks).add(task);
    }
    final groups = <TaskGroup>[pinned];

    switch (groupBy) {
      case ChecklistGroupMode.none:
        groups.add(
          TaskGroup(
            key: const AllTasksGroupKey(),
            label: '所有任务',
            tasks: regularTasks,
          ),
        );
      case ChecklistGroupMode.priority:
        final byPriority = <TaskPriority, TaskGroup>{};
        for (final priority in TaskPriority.values) {
          final group = TaskGroup(
            key: PriorityGroupKey(priority),
            label: priority.label,
          );
          byPriority[priority] = group;
          groups.add(group);
        }
        for (final task in regularTasks) {
          byPriority[task.priority]!.tasks.add(task);
        }
      case ChecklistGroupMode.checklist:
        final byChecklist = <int, TaskGroup>{};
        for (final checklist in allChecklists) {
          final group = TaskGroup(
            key: ChecklistGroupKey(checklist.id),
            label: checklist.name,
          );
          byChecklist[checklist.id] = group;
          groups.add(group);
        }
        final others = <int, TaskGroup>{};
        for (final task in regularTasks) {
          final known = byChecklist[task.checklistId];
          if (known != null) {
            known.tasks.add(task);
            continue;
          }
          final checklistId = task.checklistId ?? 0;
          others
              .putIfAbsent(checklistId, () {
                final group = TaskGroup(
                  key: ChecklistGroupKey(checklistId),
                  label: '其他清单',
                );
                groups.add(group);
                return group;
              })
              .tasks
              .add(task);
        }
      case ChecklistGroupMode.tag:
        final byTag = <String, TaskGroup>{};
        for (final tag in allTags) {
          final group = TaskGroup(key: TagGroupKey(tag), label: tag);
          byTag[tag] = group;
          groups.add(group);
        }
        final noTag = TaskGroup(key: const TagGroupKey(null), label: '无标签');
        groups.add(noTag);
        final extraTags = <String, TaskGroup>{};
        for (final task in regularTasks) {
          if (task.tags.isEmpty) {
            noTag.tasks.add(task);
            continue;
          }
          final tag = task.tags.first;
          final group =
              byTag[tag] ??
              extraTags.putIfAbsent(tag, () {
                final created = TaskGroup(key: TagGroupKey(tag), label: tag);
                groups.add(created);
                return created;
              });
          group.tasks.add(task);
        }
      case ChecklistGroupMode.date:
        const labels = <TaskDateBucket, String>{
          TaskDateBucket.overdue: '已过期',
          TaskDateBucket.earlier: '更早',
          TaskDateBucket.today: '今天',
          TaskDateBucket.tomorrow: '明天',
          TaskDateBucket.nextSevenDays: '最近7天',
          TaskDateBucket.later: '稍后',
          TaskDateBucket.none: '无日期',
        };
        final byBucket = <TaskDateBucket, TaskGroup>{};
        for (final bucket in TaskDateBucket.values) {
          final group = TaskGroup(
            key: DateGroupKey(bucket),
            label: labels[bucket]!,
          );
          byBucket[bucket] = group;
          groups.add(group);
        }
        final now = DateTime.now();
        for (final task in regularTasks) {
          byBucket[SmartListMembership.dateBucketOf(task, now: now)]!.tasks.add(
            task,
          );
        }
    }

    return groups;
  }

  static List<TaskGroup> groupPhysicalColumns(
    List<Task> tasks,
    List<ChecklistColumn> columns,
  ) {
    final orderedColumns = List<ChecklistColumn>.from(columns)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final pinned = TaskGroup(key: const PinnedGroupKey(), label: '已置顶');
    final ungrouped = TaskGroup(key: const UngroupedGroupKey(), label: '未分组');
    final columnGroups = <TaskGroup>[
      for (final column in orderedColumns)
        TaskGroup(key: ColumnGroupKey(column.id), label: column.name),
    ];
    final byColumn = <int, TaskGroup>{
      for (final group in columnGroups)
        (group.key as ColumnGroupKey).columnId: group,
    };

    for (final task in tasks) {
      if (task.isPinned) {
        pinned.tasks.add(task);
      } else if (task.columnId == null) {
        ungrouped.tasks.add(task);
      } else {
        byColumn[task.columnId]?.tasks.add(task);
      }
    }

    return [pinned, ungrouped, ...columnGroups];
  }
}
