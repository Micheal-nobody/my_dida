import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/core/utils/task_filter.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_view_preference.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_view_preference_repository.dart';
import 'package:my_dida/features/tasks/services/task_lifecycle_manager.dart';
import 'package:my_dida/features/tasks/services/task_organization_manager.dart';
import 'package:my_dida/features/tasks/services/task_query.dart';

export 'package:my_dida/features/tasks/models/task_view_state.dart'
    show TaskGroupBy, TaskSortBy, TaskViewMode;
export 'package:my_dida/features/tasks/services/task_query.dart'
    show TaskVisibleRange;

class TaskProvider with ChangeNotifier {
  TaskProvider(
    ChecklistVO? newChecklist, {
    TaskRepository? taskRepository,
    TaskCalendarProjectionService? taskCalendarProjectionService,
    TaskLifecycleManager? taskLifecycleManager,
    TaskOrganizationManager? taskOrganizationManager,
    TaskQuery? taskQuery,
    TaskViewPreferenceRepository? viewPreferenceRepository,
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
       _viewPreferenceRepository =
           viewPreferenceRepository ?? TaskViewPreferenceRepository(),
       currentChecklist = newChecklist {
    updateCurrentTasks(currentChecklist);
    unawaited(_loadGlobalTags());
  }

  final TaskRepository _taskRepository;
  final TaskLifecycleManager _taskLifecycleManager;
  final TaskOrganizationManager _taskOrganizationManager;
  final TaskQuery _taskQuery;
  final TaskViewPreferenceRepository _viewPreferenceRepository;

  List<Task> _tasks = [];
  List<Task> _currentTasks = [];
  List<ChecklistVO> _lastAllChecklists = const [];
  StreamSubscription<List<Task>>? _currentTasksSubscription;
  List<String>? _cachedGlobalTags;

  List<Task> get tasks => _tasks;

  List<Task> get currentTasks => _currentTasks;

  ChecklistVO? currentChecklist;

  TaskViewState _viewState = TaskViewState();
  int _viewRevision = 0;

  TaskViewMode get viewMode => _viewState.viewMode;

  TaskGroupBy get groupBy => _viewState.groupBy;

  TaskSortBy get sortBy => _viewState.sortBy;

  TaskVisibleRange get visibleRange => _viewState.visibleRange;

  bool get canDragCurrentTasks => currentChecklist?.isTrash != true;

  bool get canUndoTreeMove => _taskOrganizationManager.canUndoTreeMove;

  void setViewMode(TaskViewMode val) {
    if (_viewState.updateViewMode(val)) {
      _viewRevision++;
      notifyListeners();
      unawaited(_saveViewPreference());
    }
  }

  void setGroupBy(TaskGroupBy val) {
    if (_viewState.updateGroupBy(val)) {
      _viewRevision++;
      notifyListeners();
      unawaited(_saveViewPreference());
    }
  }

  void setSortBy(TaskSortBy val) {
    if (_viewState.updateSortBy(val)) {
      _viewRevision++;
      notifyListeners();
      unawaited(_saveViewPreference());
    }
  }

  void setVisibleRange(TaskVisibleRange val) {
    if (_viewState.updateVisibleRange(val)) {
      _viewRevision++;
      notifyListeners();
      unawaited(_saveViewPreference());
    }
  }

  Future<void> updatePriority(Task task, TaskPriority newPriority) async {
    await _taskLifecycleManager.updatePriority(task, newPriority);
  }

  Future<void> updateTags(Task task, List<String> newTags) async {
    await _taskLifecycleManager.updateTags(task, newTags);
    await _refreshGlobalTags();
  }

  Map<String, List<Task>> getGroupedCurrentTasks(
    List<ChecklistVO> allChecklists,
  ) {
    _lastAllChecklists = allChecklists;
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
      allTags: _cachedGlobalTags ?? const [],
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
      TaskColumnGroup(columnId: null, title: '已置顶', isPinnedGroup: true),
      TaskColumnGroup(columnId: null, title: '未分组'),
      for (final column in orderedColumns)
        TaskColumnGroup(columnId: column.id, title: column.name),
    ];
    for (final group in groups) {
      group.tasks.addAll(
        visible.where(
          (task) => group.isPinnedGroup
              ? task.isPinned
              : !task.isPinned && task.columnId == group.columnId,
        ),
      );
      _sortTasksForView(group.tasks);
    }
    return groups;
  }

  List<Task> childrenOf(Task parent) {
    final children = _currentTasks
        .where((task) => task.parentTaskId == parent.id)
        .toList();
    _sortTasksForView(children);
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

  void _sortTasksForView(List<Task> tasks) {
    if (sortBy == TaskSortBy.custom) {
      tasks.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return;
    }
    TaskFilter.sortTasks(tasks, sortBy);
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
    unawaited(_loadViewPreference(newChecklist));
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

  Future<Map<int, int>> getTaskCountsByChecklistIds(Iterable<int> ids) async {
    final counts = <int, int>{};
    for (final id in ids.toSet()) {
      final pref = await _viewPreferenceRepository.findByChecklistId(id);
      final range = pref?.visibleRange ?? TaskVisibleRange.undone;

      final bool? isDone;
      switch (range) {
        case TaskVisibleRange.undone:
          isDone = false;
          break;
        case TaskVisibleRange.done:
          isDone = true;
          break;
        case TaskVisibleRange.all:
          isDone = null;
          break;
      }
      counts[id] = await _taskRepository.getTasksCount(
        checklistId: id,
        isDone: isDone,
      );
    }
    return counts;
  }

  Future<Map<int, int>> getSmartListCounts() => _taskQuery.smartListCounts();

  // ==================================================================
  // 写入方法 (完全委派给 TaskService 处理，随后刷新本地状态与缓存)
  // ==================================================================

  Future<Task> addTask(Task newTask, {TaskSchedule? schedule}) async {
    _cachedGlobalTags = null;
    final task = await _taskLifecycleManager.addTask(
      newTask,
      schedule: schedule,
    );
    await _refreshGlobalTags();
    return task;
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
        final result = await _taskLifecycleManager.deletePermanently(task);
        await _refreshGlobalTags();
        return result;
      }
      final result = await _taskLifecycleManager.deleteTask(task);
      await _refreshGlobalTags();
      return result;
    } catch (e) {
      throw TaskException('Failed to delete task: ${e.toString()}');
    }
  }

  Future<TaskMutationResult> restoreTask(Task task) async {
    _cachedGlobalTags = null;
    final result = await _taskLifecycleManager.restoreTask(task);
    await _refreshGlobalTags();
    return result;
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

  Future<void> _loadGlobalTags() async {
    _cachedGlobalTags = await getGlobalTags();
    notifyListeners();
  }

  Future<void> _refreshGlobalTags() async {
    _cachedGlobalTags = null;
    await _loadGlobalTags();
  }

  Future<void> _loadViewPreference(ChecklistVO? checklist) async {
    if (checklist == null) return;
    final revision = _viewRevision;
    final stored = await _viewPreferenceRepository.findByChecklistId(
      checklist.id,
    );
    if (currentChecklist?.id != checklist.id || revision != _viewRevision) {
      return;
    }
    _viewState = TaskViewState(
      viewMode: stored?.viewMode ?? TaskViewMode.list,
      groupBy:
          stored?.groupBy ??
          (checklist.isSmartList ? TaskGroupBy.date : TaskGroupBy.custom),
      sortBy: stored?.sortBy ?? TaskSortBy.dueDate,
      visibleRange: stored?.visibleRange ?? TaskVisibleRange.undone,
    );
    notifyListeners();
  }

  Future<void> _saveViewPreference() async {
    final checklist = currentChecklist;
    if (checklist == null) return;
    final existing = await _viewPreferenceRepository.findByChecklistId(
      checklist.id,
    );
    await _viewPreferenceRepository.save(
      TaskViewPreference(
        checklistId: checklist.id,
        viewMode: viewMode,
        groupBy: groupBy,
        sortBy: sortBy,
        visibleRange: visibleRange,
      )..id = existing?.id ?? Isar.autoIncrement,
    );
  }

  Future<void> moveTaskToGroup(
    Task task, {
    required String groupTitle,
    int? columnId,
    int targetIndex = 0,
  }) async {
    final targetPinned = groupTitle == '已置顶';
    await _taskLifecycleManager.setPinned(task, targetPinned);
    if (targetPinned) return;

    switch (groupBy) {
      case TaskGroupBy.custom:
        await moveTopLevelTask(
          task,
          targetColumnId: columnId,
          targetIndex: targetIndex,
        );
        return;
      case TaskGroupBy.priority:
        await updatePriority(
          task,
          TaskPriority.values.firstWhere((item) => item.label == groupTitle),
        );
        return;
      case TaskGroupBy.tag:
        if (groupTitle == '无标签') {
          await updateTags(task, const []);
        } else {
          final tags = List<String>.from(task.tags)..remove(groupTitle);
          await updateTags(task, [groupTitle, ...tags]);
        }
        return;
      case TaskGroupBy.checklist:
        await updateChecklist(
          task,
          _lastAllChecklists.firstWhere((item) => item.name == groupTitle).id,
        );
        return;
      case TaskGroupBy.date:
        await _moveTaskToDateGroup(task, groupTitle);
        return;
      case TaskGroupBy.none:
        return;
    }
  }

  Future<void> _moveTaskToDateGroup(Task task, String groupTitle) async {
    if (groupTitle == '无日期') {
      await applyTaskSchedule(
        task,
        TaskSchedule.unscheduled(timezone: task.time.timezone),
      );
      return;
    }
    final now = DateTime.now();
    final target = DateTime(now.year, now.month, now.day).add(
      Duration(
        days: switch (groupTitle) {
          '已过期' || '更早' => -1,
          '今天' => 0,
          '明天' => 1,
          '最近7天' => 2,
          '稍后' => 7,
          _ => 0,
        },
      ),
    );
    final anchor = task.scheduleAnchor;
    final newTime = anchor == null
        ? TaskTime(
            endTime: target,
            timezone: task.time.timezone,
            isAllDay: true,
          )
        : () {
            final offset = target.difference(
              DateTime(anchor.year, anchor.month, anchor.day),
            );
            return task.time.copyWith(
              startTime: task.startTime?.add(offset),
              endTime: task.endTime?.add(offset),
            );
          }();
    await applyTaskSchedule(
      task,
      TaskSchedule.fromTask(task).copyWith(time: newTime),
    );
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
  TaskColumnGroup({
    required this.columnId,
    required this.title,
    this.isPinnedGroup = false,
  });

  final int? columnId;
  final String title;
  final bool isPinnedGroup;
  final List<Task> tasks = [];
}
