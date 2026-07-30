import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/core/utils/task_filter.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_lifecycle_manager.dart';
import 'package:my_dida/features/tasks/services/task_organization_manager.dart';

enum TaskViewMode {
  list,
  board;

  String get label {
    switch (this) {
      case TaskViewMode.list:
        return '列表视图';
      case TaskViewMode.board:
        return '看板视图';
    }
  }
}

enum TaskGroupBy {
  date,
  checklist,
  priority,
  tag,
  none;

  String get label {
    switch (this) {
      case TaskGroupBy.date:
        return '按日期';
      case TaskGroupBy.checklist:
        return '按清单';
      case TaskGroupBy.priority:
        return '按优先级';
      case TaskGroupBy.tag:
        return '按标签';
      case TaskGroupBy.none:
        return '无分组';
    }
  }
}

enum TaskSortBy {
  dueDate,
  priority,
  title,
  createTime,
  custom;

  String get label {
    switch (this) {
      case TaskSortBy.dueDate:
        return '按日期';
      case TaskSortBy.priority:
        return '按优先级';
      case TaskSortBy.title:
        return '按标题';
      case TaskSortBy.createTime:
        return '按创建时间';
      case TaskSortBy.custom:
        return '自定义';
    }
  }

  int Function(Task a, Task b) get comparator {
    // 置顶任务始终排在前面
    final pinSort = _pinFirstComparator;
    switch (this) {
      case TaskSortBy.dueDate:
        return (a, b) {
          final pinResult = pinSort(a, b);
          if (pinResult != 0) return pinResult;
          if (a.startTime == null && b.startTime == null) return 0;
          if (a.startTime == null) return 1;
          if (b.startTime == null) return -1;
          return a.startTime!.compareTo(b.startTime!);
        };
      case TaskSortBy.priority:
        return (a, b) {
          final pinResult = pinSort(a, b);
          if (pinResult != 0) return pinResult;
          return b.priority.index.compareTo(a.priority.index);
        };
      case TaskSortBy.title:
        return (a, b) {
          final pinResult = pinSort(a, b);
          if (pinResult != 0) return pinResult;
          return a.name.compareTo(b.name);
        };
      case TaskSortBy.createTime:
        return (a, b) {
          final pinResult = pinSort(a, b);
          if (pinResult != 0) return pinResult;
          return b.id.compareTo(a.id);
        };
      case TaskSortBy.custom:
        return (a, b) {
          final pinResult = pinSort(a, b);
          if (pinResult != 0) return pinResult;
          return 0;
        };
    }
  }
}

final int Function(Task a, Task b) _pinFirstComparator = (Task a, Task b) {
  if (a.isPinned == b.isPinned) return 0;
  return a.isPinned ? -1 : 1;
};

enum TaskVisibleRange { all, undone, done }

class TaskProvider with ChangeNotifier {
  TaskProvider(
    ChecklistVO? newChecklist, {
    TaskRepository? taskRepository,
    TaskCalendarProjectionService? taskCalendarProjectionService,
    TaskLifecycleManager? taskLifecycleManager,
    TaskOrganizationManager? taskOrganizationManager,
  }) : _taskRepository = taskRepository ?? getIt<TaskRepository>(),
       _taskCalendarProjectionService =
           taskCalendarProjectionService ??
           getIt<TaskCalendarProjectionService>(),
       _taskLifecycleManager =
           taskLifecycleManager ?? getIt<TaskLifecycleManager>(),
       _taskOrganizationManager =
           taskOrganizationManager ??
           (getIt.isRegistered<TaskOrganizationManager>()
               ? getIt<TaskOrganizationManager>()
               : TaskOrganizationManager()),
       currentChecklist = newChecklist {
    updateCurrentTasks(currentChecklist);
  }

  final TaskRepository _taskRepository;
  final TaskCalendarProjectionService _taskCalendarProjectionService;
  final TaskLifecycleManager _taskLifecycleManager;
  final TaskOrganizationManager _taskOrganizationManager;

  List<Task> _tasks = [];
  List<Task> _currentTasks = [];
  StreamSubscription<List<Task>>? _currentTasksSubscription;
  List<String>? _cachedGlobalTags;

  List<Task> get tasks => _tasks;

  List<Task> get currentTasks => _currentTasks;

  ChecklistVO? currentChecklist;

  // UI 筛选与视图状态
  TaskViewMode _viewMode = TaskViewMode.list;
  TaskGroupBy _groupBy = TaskGroupBy.date;
  TaskSortBy _sortBy = TaskSortBy.dueDate;
  TaskVisibleRange _visibleRange = TaskVisibleRange.undone;

  TaskViewMode get viewMode => _viewMode;

  TaskGroupBy get groupBy => _groupBy;

  TaskSortBy get sortBy => _sortBy;

  TaskVisibleRange get visibleRange => _visibleRange;

  bool get canDragCurrentTasks =>
      currentChecklist?.isSmartList == false &&
      currentChecklist?.sortMode == ChecklistSortMode.custom;

  bool get canUndoTreeMove => _taskOrganizationManager.canUndoTreeMove;

  void setViewMode(TaskViewMode val) {
    if (_viewMode != val) {
      _viewMode = val;
      notifyListeners();
    }
  }

  void setGroupBy(TaskGroupBy val) {
    if (_groupBy != val) {
      _groupBy = val;
      notifyListeners();
    }
  }

  void setSortBy(TaskSortBy val) {
    if (_sortBy != val) {
      _sortBy = val;
      notifyListeners();
    }
  }

  void setVisibleRange(TaskVisibleRange val) {
    if (_visibleRange != val) {
      _visibleRange = val;
      notifyListeners();
    }
  }

  Future<void> updatePriority(Task task, TaskPriority newPriority) async {
    await _taskLifecycleManager.updatePriority(task, newPriority);
  }

  Future<void> updateTags(Task task, List<String> newTags) async {
    await _taskLifecycleManager.updateTags(task, newTags);
    if (_cachedGlobalTags != null) {
      final uniqueNewTags = newTags
          .where((t) => !_cachedGlobalTags!.contains(t))
          .toList();
      if (uniqueNewTags.isNotEmpty) {
        _cachedGlobalTags!.addAll(uniqueNewTags);
        _cachedGlobalTags!.sort();
      }
    }
  }

  Map<String, List<Task>> getGroupedCurrentTasks(
    List<ChecklistVO> allChecklists,
  ) {
    // 1. 过滤可见范围
    List<Task> filtered = List.from(_currentTasks);
    if (currentChecklist != null &&
        !currentChecklist!.isCompleted &&
        !currentChecklist!.isTrash) {
      if (_visibleRange == TaskVisibleRange.undone) {
        filtered = filtered.where((t) => !t.isDone).toList();
      } else if (_visibleRange == TaskVisibleRange.done) {
        filtered = filtered.where((t) => t.isDone).toList();
      }
    }

    // 2. 按照 selected sortBy 进行排序
    TaskFilter.sortTasks(filtered, _sortBy);

    // 3. 根据 groupBy 进行分组
    final Map<String, List<Task>> grouped = TaskFilter.groupTasks(
      filtered,
      _groupBy,
      allChecklists,
    );

    return grouped;
  }

  List<TaskColumnGroup> getPhysicalTaskGroups(List<ChecklistColumn> columns) {
    final checklist = currentChecklist;
    if (checklist == null || checklist.isSmartList) return const [];
    final visible = _filterVisible(
      _currentTasks,
    ).where((task) => task.parentTaskId == null).toList();
    final orderedColumns = List<ChecklistColumn>.from(columns)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final groups = <TaskColumnGroup>[
      TaskColumnGroup(columnId: null, title: '未分组'),
      for (final column in orderedColumns)
        TaskColumnGroup(columnId: column.id, title: column.name),
    ];
    for (final group in groups) {
      group.tasks.addAll(
        visible.where((task) => task.columnId == group.columnId),
      );
      _sortPhysical(group.tasks, checklist.sortMode);
    }
    return groups;
  }

  List<Task> childrenOf(Task parent) {
    final children = _currentTasks
        .where((task) => task.parentTaskId == parent.id)
        .toList();
    _sortPhysical(
      children,
      currentChecklist?.sortMode ?? ChecklistSortMode.custom,
    );
    return children;
  }

  List<Task> _filterVisible(List<Task> source) {
    if (_visibleRange == TaskVisibleRange.undone) {
      return source.where((task) => !task.isDone).toList();
    }
    if (_visibleRange == TaskVisibleRange.done) {
      return source.where((task) => task.isDone).toList();
    }
    return List<Task>.from(source);
  }

  void _sortPhysical(List<Task> tasks, ChecklistSortMode mode) {
    tasks.sort(switch (mode) {
      ChecklistSortMode.custom => (a, b) => a.sortOrder.compareTo(b.sortOrder),
      ChecklistSortMode.dueDate => (a, b) {
        final left = a.endTime;
        final right = b.endTime;
        if (left == null) return right == null ? 0 : 1;
        if (right == null) return -1;
        return left.compareTo(right);
      },
      ChecklistSortMode.priority => (a, b) => b.priority.index.compareTo(
        a.priority.index,
      ),
      ChecklistSortMode.title => (a, b) => a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      ),
    });
  }

  Future<void> moveTopLevelTask(
    Task task, {
    required int? targetColumnId,
    required int targetIndex,
  }) async {
    final checklist = currentChecklist;
    if (checklist == null || checklist.isSmartList) {
      throw StateError('智能清单不支持任务拖动');
    }
    await _taskOrganizationManager.moveTopLevelTask(
      taskId: task.id,
      checklistId: checklist.id,
      targetColumnId: targetColumnId,
      targetIndex: targetIndex,
      sortMode: checklist.sortMode,
    );
  }

  Future<void> reorderChild(Task task, int targetIndex) async {
    final parentId = task.parentTaskId;
    if (parentId == null) throw StateError('任务不是子任务');
    await _taskOrganizationManager.reorderChild(
      taskId: task.id,
      parentTaskId: parentId,
      targetIndex: targetIndex,
      sortMode: currentChecklist?.sortMode ?? ChecklistSortMode.dueDate,
    );
  }

  Future<void> moveTreeToChecklist(Task root, int targetChecklistId) =>
      _taskOrganizationManager.moveTreeToChecklist(root.id, targetChecklistId);

  Future<void> undoLastTreeMove() =>
      _taskOrganizationManager.undoLastTreeMove();

  // ==================================================================
  // 查询方法 (direct Repository access)
  // ==================================================================

  Future<void> updateCurrentTasks(ChecklistVO? newChecklist) async {
    currentChecklist = newChecklist;
    await _currentTasksSubscription?.cancel();

    final Stream<List<Task>> stream;
    if (newChecklist == null || newChecklist.isToday) {
      stream = _taskRepository.watchTodayTasks();
    } else if (newChecklist.isTomorrow) {
      stream = _taskRepository.watchTomorrowTasks();
    } else if (newChecklist.isNextSevenDays) {
      stream = _taskRepository.watchNext7DaysTasks();
    } else if (newChecklist.isAll) {
      stream = _taskRepository.watchAllIncompleteTasks();
    } else if (newChecklist.isCompleted) {
      stream = _taskRepository.watchAllCompletedTasks();
    } else if (newChecklist.isTrash) {
      stream = _taskRepository.watchTrashTasks();
    } else {
      stream = _taskRepository.watchByChecklistId(newChecklist.id);
    }

    _currentTasksSubscription = stream.listen((tasks) {
      _currentTasks = tasks;
      notifyListeners();
    });
  }

  Future<void> loadAllTasks() async {
    _tasks = await _taskRepository.getAllData();
    notifyListeners();
  }

  Future<List<Task>> loadTasksForDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final tasks = await _taskRepository.getTasksForDateRange(
      startDate,
      endDate,
    );
    _tasks = tasks;
    return tasks;
  }

  Stream<Task?> watchTaskById(int id) => _taskRepository.watchById(id);

  Stream<List<Task>> watchAllTasks() => _taskRepository.watchAllTasks();

  @override
  void dispose() {
    _currentTasksSubscription?.cancel();
    super.dispose();
  }

  Future<List<String>> getGlobalTags() async {
    if (_cachedGlobalTags != null) {
      return _cachedGlobalTags!;
    }
    final allTasks = await _taskRepository.getAllData();
    final tags = allTasks.expand((t) => t.tags).toSet().toList()..sort();
    _cachedGlobalTags = tags;
    return tags;
  }

  Future<Task?> getTaskById(int id) => _taskRepository.selectActiveById(id);

  Future<List<Task>> getTasksByIds(List<int> ids) async {
    final tasks = <Task>[];
    for (final id in ids) {
      final task = await _taskRepository.selectActiveById(id);
      if (task != null) {
        tasks.add(task);
      }
    }
    return tasks;
  }

  Future<Map<int, int>> getTaskCountsByChecklistIds(Iterable<int> ids) async {
    final counts = <int, int>{};
    for (final id in ids.toSet()) {
      final tasks = await _taskRepository.getTasksByChecklistId(id);
      counts[id] = tasks.length;
    }
    return counts;
  }

  Future<Map<int, int>> getSmartListCounts() async {
    final counts = <int, int>{};

    counts[AppConstants.todayCheckList.id] = await _taskRepository
        .getTodayTasksCount();
    counts[AppConstants.tomorrowCheckList.id] = await _taskRepository
        .getTomorrowTasksCount();
    counts[AppConstants.nextSevenDaysCheckList.id] = await _taskRepository
        .getNext7DaysTasksCount();
    counts[AppConstants.allCheckList.id] = await _taskRepository
        .getAllIncompleteTasksCount();
    counts[AppConstants.completedCheckList.id] = await _taskRepository
        .getAllCompletedTasksCount();
    counts[AppConstants.trashCheckList.id] = await _taskRepository
        .getTrashTasksCount();

    return counts;
  }

  // ==================================================================
  // 写入方法 (完全委派给 TaskService 处理，随后刷新本地状态与缓存)
  // ==================================================================

  Future<Task> addTask(Task newTask) async {
    _cachedGlobalTags = null;
    return _taskLifecycleManager.addTask(newTask);
  }

  Future<void> updateTaskIsDone(Task task, bool value) async {
    await _taskLifecycleManager.updateTaskIsDone(task, value);
  }

  Future<void> updateTitle(Task task, String newTitle) async {
    await _taskLifecycleManager.updateTitle(task, newTitle);
  }

  Future<void> updateDescription(Task task, String newDesc) async {
    await _taskLifecycleManager.updateDescription(task, newDesc);
  }

  Future<void> toggleCheckpoint(Task task, int index, bool value) async {
    await _taskLifecycleManager.toggleCheckpoint(task, index, value);
  }

  Future<void> renameCheckpoint(Task task, int index, String newName) async {
    await _taskLifecycleManager.renameCheckpoint(task, index, newName);
  }

  Future<void> addCheckpoint(Task task) async {
    await _taskLifecycleManager.addCheckpoint(task);
  }

  Future<void> removeCheckpoint(Task task, int index) async {
    await _taskLifecycleManager.removeCheckpoint(task, index);
  }

  Future<int> createSubTask(
    Task parent, {
    String name = UIStrings.subTask,
  }) async => _taskLifecycleManager.createSubTask(parent, name: name);

  Future<void> deleteSubTask(Task parent, int subTaskId) async {
    await _taskLifecycleManager.deleteSubTask(parent, subTaskId);
  }

  Future<void> updateChecklist(Task task, int? newChecklistId) async {
    if (newChecklistId == null) throw StateError('目标清单不能为空');
    await moveTreeToChecklist(task, newChecklistId);
  }

  Future<void> updateStartTime(
    Task task,
    DateTime? newStartTime, {
    bool? isAllDay,
  }) async {
    await _taskLifecycleManager.updateStartTime(
      task,
      newStartTime,
      isAllDay: isAllDay,
    );
  }

  Future<void> updateEndTime(
    Task task,
    DateTime? newEndTime, {
    bool? isAllDay,
  }) async {
    await _taskLifecycleManager.updateEndTime(
      task,
      newEndTime,
      isAllDay: isAllDay,
    );
  }

  Future<void> updateTimeRange(
    Task task,
    DateTime? newStartTime,
    DateTime? newEndTime, {
    bool? isAllDay,
  }) async {
    await _taskLifecycleManager.updateTimeRange(
      task,
      newStartTime,
      newEndTime,
      isAllDay: isAllDay,
    );
  }

  Future<void> updateTaskSchedule(
    Task task, {
    required TaskTime time,
    required RepeatPattern repeat,
    required bool notificationEnabled,
    List<int> reminderOffsets = const [],
    List<AllDayReminder> allDayReminders = const [],
  }) => _taskLifecycleManager.updateTaskSchedule(
    task,
    time: time,
    repeat: repeat,
    notificationEnabled: notificationEnabled,
    reminderOffsets: reminderOffsets,
    allDayReminders: allDayReminders,
  );

  Future<void> clearTaskSchedule(Task task) async {
    await _taskLifecycleManager.clearTaskSchedule(task);
  }

  Future<void> updateRRule(Task task, RepeatPattern? rrule) async {
    await _taskLifecycleManager.updateRRule(task, rrule);
  }

  Future<void> updateTaskReminder(
    Task task, {
    required bool enabled,
    int? offsetMinutes,
    List<int>? reminderOffsets,
  }) async {
    await _taskLifecycleManager.updateTaskReminder(
      task,
      enabled: enabled,
      offsetMinutes: offsetMinutes,
      reminderOffsets: reminderOffsets,
    );
  }

  Future<List<Task>> searchIncompleteTasks(String query) async {
    final allTasks = await _taskRepository.getAllData();
    final incompleteTasks = allTasks.where((task) => !task.isDone).toList()
      ..sort((a, b) => b.id.compareTo(a.id));

    if (query.isEmpty) {
      return incompleteTasks.take(10).toList();
    }

    final normalizedQuery = query.toLowerCase();
    return incompleteTasks
        .where(
          (task) =>
              task.name.toLowerCase().contains(normalizedQuery) ||
              task.description.toLowerCase().contains(normalizedQuery),
        )
        .toList();
  }

  Future<List<Task>> searchTasks({
    required String query,
    required TaskVisibleRange statusFilter,
    required bool searchInText,
    required bool searchInSubtasks,
    required bool searchInNotes,
  }) async {
    final allTasks = await _taskRepository.getAllData();
    allTasks.sort((a, b) => b.id.compareTo(a.id));

    if (query.isEmpty) {
      return [];
    }

    final normalizedQuery = query.toLowerCase();
    return allTasks.where((task) {
      // 1. 过滤完成状态
      if (statusFilter == TaskVisibleRange.undone && task.isDone) {
        return false;
      }
      if (statusFilter == TaskVisibleRange.done && !task.isDone) {
        return false;
      }

      // 2. 匹配关键字
      bool matches = false;
      final searchAll = !searchInText && !searchInSubtasks && !searchInNotes;

      if ((searchInText || searchAll) &&
          task.name.toLowerCase().contains(normalizedQuery)) {
        matches = true;
      }
      if (!matches &&
          (searchInNotes || searchAll) &&
          task.description.toLowerCase().contains(normalizedQuery)) {
        matches = true;
      }
      if (!matches && (searchInSubtasks || searchAll)) {
        for (final cp in task.checkpoints) {
          if (cp.name.toLowerCase().contains(normalizedQuery)) {
            matches = true;
            break;
          }
        }
      }

      return matches;
    }).toList();
  }

  Future<TaskMutationResult> deleteTask(Task task) async {
    try {
      _cachedGlobalTags = null;
      if (currentChecklist != null && currentChecklist!.isTrash) {
        return _taskLifecycleManager.deletePermanently(task);
      }
      return _taskLifecycleManager.deleteTask(task);
    } catch (e) {
      throw TaskException('Failed to delete task: ${e.toString()}');
    }
  }

  Future<TaskMutationResult> restoreTask(Task task) async {
    _cachedGlobalTags = null;
    return _taskLifecycleManager.restoreTask(task);
  }

  Future<TaskMutationResult> emptyTrash() async {
    _cachedGlobalTags = null;
    return _taskLifecycleManager.emptyTrash();
  }

  Future<void> associateMainTask(Task subTask, Task mainTask) async {
    await _taskLifecycleManager.associateMainTask(subTask, mainTask);
  }

  Future<void> copyTask(Task originalTask) async {
    await _taskLifecycleManager.copyTask(originalTask);
  }

  Future<void> togglePin(Task task) async {
    await _taskLifecycleManager.togglePin(task);
  }

  Future<TaskCalendarViewData> loadCalendarTaskViewData({
    required List<DateTime> visibleDates,
    required Map<DateTime, int> rruleBatchLimit,
    int futureHorizonDays = 30,
  }) async {
    if (visibleDates.isEmpty) {
      return const TaskCalendarViewData(
        tasksForDates: {},
        allDayTasksForDates: {},
        crossDayTasks: [],
        crossDayTaskCountForDates: {},
        rruleHasMore: {},
      );
    }

    final startDate = visibleDates.first;
    final futureEndDate = visibleDates.last.add(
      Duration(days: futureHorizonDays),
    );
    final allTasks = await loadTasksForDateRange(startDate, futureEndDate);
    return _taskCalendarProjectionService.buildCalendarTaskViewData(
      tasks: allTasks,
      visibleDates: visibleDates,
      rruleBatchLimit: rruleBatchLimit,
      futureHorizonDays: futureHorizonDays,
    );
  }

  // ==================================================================
  // 刷新与重载辅助方法
  // ==================================================================
}

class TaskColumnGroup {
  TaskColumnGroup({required this.columnId, required this.title});
  final int? columnId;
  final String title;
  final List<Task> tasks = [];
}
