import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/services/smart_list_membership.dart';

/// 任务分组的类型化身份，只描述分组语义，不承载展示文案。
sealed class TaskGroupKey {
  const TaskGroupKey();
}

/// 已置顶分组，所有分组模式共用。
class PinnedGroupKey extends TaskGroupKey {
  const PinnedGroupKey();

  @override
  bool operator ==(Object other) => other is PinnedGroupKey;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// 无分组模式下的「所有任务」。
class AllTasksGroupKey extends TaskGroupKey {
  const AllTasksGroupKey();

  @override
  bool operator ==(Object other) => other is AllTasksGroupKey;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// 优先级分组。
class PriorityGroupKey extends TaskGroupKey {
  const PriorityGroupKey(this.priority);

  final TaskPriority priority;

  @override
  bool operator ==(Object other) =>
      other is PriorityGroupKey && other.priority == priority;

  @override
  int get hashCode => Object.hash(PriorityGroupKey, priority);
}

/// 标签分组，[tag] 为 null 表示「无标签」。
class TagGroupKey extends TaskGroupKey {
  const TagGroupKey(this.tag);

  final String? tag;

  @override
  bool operator ==(Object other) => other is TagGroupKey && other.tag == tag;

  @override
  int get hashCode => Object.hash(TagGroupKey, tag);
}

/// 清单分组。
class ChecklistGroupKey extends TaskGroupKey {
  const ChecklistGroupKey(this.checklistId);

  final int checklistId;

  @override
  bool operator ==(Object other) =>
      other is ChecklistGroupKey && other.checklistId == checklistId;

  @override
  int get hashCode => Object.hash(ChecklistGroupKey, checklistId);
}

/// 日期分组。
class DateGroupKey extends TaskGroupKey {
  const DateGroupKey(this.bucket);

  final TaskDateBucket bucket;

  @override
  bool operator ==(Object other) =>
      other is DateGroupKey && other.bucket == bucket;

  @override
  int get hashCode => Object.hash(DateGroupKey, bucket);
}

/// 物理列分组。
class ColumnGroupKey extends TaskGroupKey {
  const ColumnGroupKey(this.columnId);

  final int columnId;

  @override
  bool operator ==(Object other) =>
      other is ColumnGroupKey && other.columnId == columnId;

  @override
  int get hashCode => Object.hash(ColumnGroupKey, columnId);
}

/// 物理清单中未分配到列的「未分组」。
class UngroupedGroupKey extends TaskGroupKey {
  const UngroupedGroupKey();

  @override
  bool operator ==(Object other) => other is UngroupedGroupKey;

  @override
  int get hashCode => runtimeType.hashCode;
}

class TaskGroup {
  TaskGroup({required this.key, required this.label, List<Task>? tasks})
    : tasks = tasks ?? <Task>[];

  final TaskGroupKey key;

  /// 仅供 UI 展示，不参与分组归属与拖拽目标解析。
  final String label;

  final List<Task> tasks;
}

/// 分页后的分组视图：[tasks] 为当前可见任务，[totalTaskCount] 为分组内全部任务数。
class PagedTaskGroup {
  PagedTaskGroup({
    required this.group,
    required this.tasks,
    required this.totalTaskCount,
  });

  final TaskGroup group;
  final List<Task> tasks;
  final int totalTaskCount;
}

/// 按分组顺序依次放行任务，总可见数量不超过 [limit]，保持原有全局排序。
List<PagedTaskGroup> paginateTaskGroups(List<TaskGroup> groups, int limit) {
  if (limit <= 0) return const [];
  var remaining = limit;
  final result = <PagedTaskGroup>[];
  for (final group in groups) {
    if (group.tasks.isEmpty) continue;
    final take = remaining < group.tasks.length
        ? remaining
        : group.tasks.length;
    result.add(
      PagedTaskGroup(
        group: group,
        tasks: take == group.tasks.length
            ? group.tasks
            : group.tasks.sublist(0, take),
        totalTaskCount: group.tasks.length,
      ),
    );
    remaining -= take;
    if (remaining <= 0) break;
  }
  return result;
}
