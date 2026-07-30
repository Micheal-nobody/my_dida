import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/core/utils/task_filter.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_lifecycle_manager.dart';
import 'package:my_dida/features/tasks/services/task_organization_manager.dart';
import 'package:my_dida/features/tasks/services/task_query.dart';

export 'package:my_dida/features/tasks/services/task_query.dart'
    show TaskVisibleRange;
export 'package:my_dida/features/tasks/models/task_view_state.dart'
    show TaskGroupBy, TaskSortBy, TaskViewMode;

class TaskProvider with ChangeNotifier {
  TaskProvider(
    ChecklistVO? newChecklist, {
    TaskRepository? taskRepository,
    TaskCalendarProjectionService? taskCalendarProjectionService,
    TaskLifecycleManager? taskLifecycleManager,
    TaskOrganizationManager? taskOrganizationManager,
    TaskQuery? taskQuery,
  }) : _taskRepository = taskRepository ?? getIt<TaskRepository>(),
       _taskLifecycleManager =
           taskLifecycleManager ?? getIt<TaskLifecycleManager>(),
       _taskOrganizationManager =
           taskOrganizationManager ??
           (getIt.isRegistered<TaskOrganizationManager>()
               ? getIt<TaskOrganizationManager>()
               : TaskOrganizationManager()),
       _taskQuery =
           taskQuery ??
           TaskQuery(
             repository: taskRepository ?? getIt<TaskRepository>(),
             calendarProjection:
                 taskCalendarProjectionService ??
                 getIt<TaskCalendarProjectionService>(),
           ),
       currentChecklist = newChecklist {
    updateCurrentTasks(currentChecklist);
  }

  final TaskRepository _taskRepository;
  final TaskLifecycleManager _taskLifecycleManager;
  final TaskOrganizationManager _taskOrganizationManager;
  final TaskQuery _taskQuery;

  List<Task> _tasks = [];
  List<Task> _currentTasks = [];
  StreamSubscription<List<Task>>? _currentTasksSubscription;
  List<String>? _cachedGlobalTags;

  List<Task> get tasks => _tasks;

  List<Task> get currentTasks => _currentTasks;

  ChecklistVO? currentChecklist;

  final TaskViewState _viewState = TaskViewState();

  TaskViewMode get viewMode => _viewState.viewMode;

  TaskGroupBy get groupBy => _viewState.groupBy;

  TaskSortBy get sortBy => _viewState.sortBy;

  TaskVisibleRange get visibleRange => _viewState.visibleRange;

  bool get canDragCurrentTasks =>
      currentChecklist?.isSmartList == false &&
      currentChecklist?.sortMode == ChecklistSortMode.custom;

  bool get canUndoTreeMove => _taskOrganizationManager.canUndoTreeMove;

  void setViewMode(TaskViewMode val) {
    if (_viewState.updateViewMode(val)) notifyListeners();
  }

  void setGroupBy(TaskGroupBy val) {
    if (_viewState.updateGroupBy(val)) notifyListeners();
  }

  void setSortBy(TaskSortBy val) {
    if (_viewState.updateSortBy(val)) notifyListeners();
  }

  void setVisibleRange(TaskVisibleRange val) {
    if (_viewState.updateVisibleRange(val)) notifyListeners();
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
      if (visibleRange == TaskVisibleRange.undone) {
        filtered = filtered.where((t) => !t.isDone).toList();
      } else if (visibleRange == TaskVisibleRange.done) {
        filtered = filtered.where((t) => t.isDone).toList();
      }
    }

    // 2. 按照 selected sortBy 进行排序
    TaskFilter.sortTasks(filtered, sortBy);

    // 3. 根据 groupBy 进行分组
    final Map<String, List<Task>> grouped = TaskFilter.groupTasks(
      filtered,
      groupBy,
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
    if (visibleRange == TaskVisibleRange.undone) {
      return source.where((task) => !task.isDone).toList();
    }
    if (visibleRange == TaskVisibleRange.done) {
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

  Future<Task?> getTaskById(int id) => _taskQuery.byId(id);

  Future<List<Task>> getTasksByIds(List<int> ids) => _taskQuery.byIds(ids);

  Future<Map<int, int>> getTaskCountsByChecklistIds(Iterable<int> ids) =>
      _taskQuery.countsByChecklistIds(ids);

  Future<Map<int, int>> getSmartListCounts() => _taskQuery.smartListCounts();

  // ==================================================================
  // 写入方法 (完全委派给 TaskService 处理，随后刷新本地状态与缓存)
  // ==================================================================

  Future<Task> addTask(Task newTask, {TaskSchedule? schedule}) async {
    _cachedGlobalTags = null;
    return _taskLifecycleManager.addTask(newTask, schedule: schedule);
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

  Future<TaskMutationResult> applyTaskSchedule(
    Task task,
    TaskSchedule schedule,
  ) => _taskLifecycleManager.applyTaskSchedule(task, schedule);

  Future<List<Task>> searchIncompleteTasks(String query) =>
      _taskQuery.searchIncomplete(query);

  Future<List<Task>> searchTasks({
    required String query,
    required TaskVisibleRange statusFilter,
    required bool searchInText,
    required bool searchInSubtasks,
    required bool searchInNotes,
  }) => _taskQuery.search(
    query: query,
    statusFilter: statusFilter,
    searchInText: searchInText,
    searchInSubtasks: searchInSubtasks,
    searchInNotes: searchInNotes,
  );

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
  }) => _taskQuery.calendarView(
    visibleDates: visibleDates,
    rruleBatchLimit: rruleBatchLimit,
    futureHorizonDays: futureHorizonDays,
  );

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
