import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/repositories/task_query.dart';

enum TaskViewMode {
  list,
  board;

  String get label => switch (this) {
    TaskViewMode.list => '列表视图',
    TaskViewMode.board => '看板视图',
  };
}

enum TaskGroupBy {
  custom,
  date,
  checklist,
  priority,
  tag,
  none;

  String get label => switch (this) {
    TaskGroupBy.custom => '自定义',
    TaskGroupBy.date => '按日期',
    TaskGroupBy.checklist => '按清单',
    TaskGroupBy.priority => '按优先级',
    TaskGroupBy.tag => '按标签',
    TaskGroupBy.none => '无分组',
  };
}

enum TaskSortBy {
  dueDate,
  priority,
  title,
  createTime,
  custom;

  String get label => switch (this) {
    TaskSortBy.dueDate => '按日期',
    TaskSortBy.priority => '按优先级',
    TaskSortBy.title => '按标题',
    TaskSortBy.createTime => '按创建时间',
    TaskSortBy.custom => '自定义',
  };

  int Function(Task a, Task b) get comparator => switch (this) {
    TaskSortBy.dueDate => (a, b) {
      final pinResult = _pinFirst(a, b);
      if (pinResult != 0) return pinResult;
      if (a.scheduleAnchor == null && b.scheduleAnchor == null) return 0;
      if (a.scheduleAnchor == null) return 1;
      if (b.scheduleAnchor == null) return -1;
      return a.scheduleAnchor!.compareTo(b.scheduleAnchor!);
    },
    TaskSortBy.priority => (a, b) {
      final pinResult = _pinFirst(a, b);
      return pinResult != 0
          ? pinResult
          : b.priority.index.compareTo(a.priority.index);
    },
    TaskSortBy.title => (a, b) {
      final pinResult = _pinFirst(a, b);
      return pinResult != 0 ? pinResult : a.name.compareTo(b.name);
    },
    TaskSortBy.createTime => (a, b) {
      final pinResult = _pinFirst(a, b);
      return pinResult != 0 ? pinResult : b.id.compareTo(a.id);
    },
    TaskSortBy.custom => _pinFirst,
  };
}

int _pinFirst(Task a, Task b) {
  if (a.isPinned == b.isPinned) return 0;
  return a.isPinned ? -1 : 1;
}

class TaskViewState {
  TaskViewState({
    this.viewMode = TaskViewMode.list,
    this.groupBy = TaskGroupBy.date,
    this.sortBy = TaskSortBy.dueDate,
    this.visibleRange = TaskVisibleRange.undone,
  });

  TaskViewMode viewMode;
  TaskGroupBy groupBy;
  TaskSortBy sortBy;
  TaskVisibleRange visibleRange;

  bool updateViewMode(TaskViewMode value) =>
      _replace(current: viewMode, next: value, assign: () => viewMode = value);

  bool updateGroupBy(TaskGroupBy value) =>
      _replace(current: groupBy, next: value, assign: () => groupBy = value);

  bool updateSortBy(TaskSortBy value) =>
      _replace(current: sortBy, next: value, assign: () => sortBy = value);

  bool updateVisibleRange(TaskVisibleRange value) => _replace(
    current: visibleRange,
    next: value,
    assign: () => visibleRange = value,
  );

  bool _replace<T>({
    required T current,
    required T next,
    required void Function() assign,
  }) {
    if (current == next) return false;
    assign();
    return true;
  }
}
