import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/core/utils/task_filter.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_column_group.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_view_preference.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_view_preference_repository.dart';
import 'package:my_dida/features/tasks/services/task_command_service.dart';
import 'package:my_dida/features/tasks/services/task_organization_manager.dart';

export 'package:my_dida/features/tasks/models/task_view_state.dart'
    show TaskGroupBy, TaskSortBy, TaskViewMode;

class TaskProvider with ChangeNotifier {
  TaskProvider({
    required this.taskRepository,
    required this.taskCommands,
    required this.taskOrganizationManager,
    required this.viewPreferenceRepository,
    required this.taskCalendarProjectionService,
    this.currentChecklist,
  }) {
    //监听 tasks 数据库中所有的 tags
    _tagSubscription = taskRepository.watchAllTags().listen((event) {
      globalTags = event.expand((tags) => tags).toSet().toList();
      notifyListeners();
    });

    updateCurrentTasks(currentChecklist);
    _calendarTasksSubscription = taskRepository.watchAllTasks().listen((tasks) {
      _tasks = tasks;
      _calendarChanges.notifyListeners();
      notifyListeners();
    });
  }

  final TaskRepository taskRepository;
  final TaskCommandService taskCommands;
  final TaskOrganizationManager taskOrganizationManager;
  final TaskViewPreferenceRepository viewPreferenceRepository;
  final TaskCalendarProjectionService taskCalendarProjectionService;

  List<Task> _tasks = [];
  StreamSubscription<List<Task>>? _currentTasksSubscription;
  StreamSubscription<List<Task>>? _calendarTasksSubscription;

  List<Task> _currentTasks = [];
  List<ChecklistVO> _lastAllChecklists = const [];
  final ChangeNotifier _calendarChanges = ChangeNotifier();

  late final List<String> globalTags;
  late final StreamSubscription<List<List<String>>> _tagSubscription;

  ChecklistVO? currentChecklist;
  TaskViewState _viewState = TaskViewState();
  int _viewRevision = 0;

  List<Task> get tasks => _tasks;

  TaskViewState get viewState => _viewState;

  List<Task> get currentTasks => _currentTasks;

  Listenable get calendarChanges => _calendarChanges;

  bool get canDragCurrentTasks => currentChecklist?.isTrash != true;

  bool get canUndoTreeMove => taskOrganizationManager.canUndoTreeMove;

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

  Map<String, List<Task>> getGroupedCurrentTasks(
    List<ChecklistVO> allChecklists,
  ) {
    _lastAllChecklists = allChecklists;
    // 1. 过滤可见范围
    List<Task> filtered = List.from(_currentTasks);
    if (currentChecklist != null &&
        !currentChecklist!.isCompleted &&
        !currentChecklist!.isTrash) {
      if (_viewState.visibleRange == TaskVisibleRange.undone) {
        filtered = filtered.where((t) => !t.isDone).toList();
      } else if (_viewState.visibleRange == TaskVisibleRange.done) {
        filtered = filtered.where((t) => t.isDone).toList();
      }
    }

    // 2. 按照 selected sortBy 进行排序
    TaskFilter.sortTasks(filtered, _viewState.sortBy);

    // 3. 根据 groupBy 进行分组
    final Map<String, List<Task>> grouped = TaskFilter.groupTasks(
      filtered,
      _viewState.groupBy,
      allChecklists,
      allTags: globalTags,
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
    if (_viewState.visibleRange == TaskVisibleRange.undone) {
      return source.where((task) => !task.isDone).toList();
    }
    if (_viewState.visibleRange == TaskVisibleRange.done) {
      return source.where((task) => task.isDone).toList();
    }
    return List<Task>.from(source);
  }

  void _sortTasksForView(List<Task> tasks) {
    if (_viewState.sortBy == TaskSortBy.custom) {
      tasks.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return;
    }
    TaskFilter.sortTasks(tasks, _viewState.sortBy);
  }

  // Future<void> moveTopLevelTask(
  //   Task task, {
  //   required int? targetColumnId,
  //   required int targetIndex,
  // }) async {
  //   final checklist = currentChecklist;
  //   if (checklist == null || checklist.isSmartList) {
  //     throw StateError('智能清单不支持任务拖动');
  //   }
  //   await taskOrganizationManager.moveTopLevelTask(
  //     taskId: task.id,
  //     checklistId: checklist.id,
  //     targetColumnId: targetColumnId,
  //     targetIndex: targetIndex,
  //     sortMode: checklist.sortMode,
  //   );
  // }

  // Future<void> reorderChild(Task task, int targetIndex) async {
  //   final parentId = task.parentTaskId;
  //   if (parentId == null) throw StateError('任务不是子任务');
  //   await taskOrganizationManager.reorderChild(
  //     taskId: task.id,
  //     parentTaskId: parentId,
  //     targetIndex: targetIndex,
  //     sortMode: currentChecklist?.sortMode ?? ChecklistSortMode.dueDate,
  //   );
  // }

  Future<void> undoLastTreeMove() => taskOrganizationManager.undoLastTreeMove();

  Future<void> updateCurrentTasks(ChecklistVO? newChecklist) async {
    currentChecklist = newChecklist;
    await _currentTasksSubscription?.cancel();

    final Stream<List<Task>> stream;
    if (newChecklist == null || newChecklist.isToday) {
      stream = taskRepository.watchTodayTasks();
    } else if (newChecklist.isTomorrow) {
      stream = taskRepository.watchTomorrowTasks();
    } else if (newChecklist.isNextSevenDays) {
      stream = taskRepository.watchNext7DaysTasks();
    } else if (newChecklist.isAll) {
      stream = taskRepository.watchAllIncompleteTasks();
    } else if (newChecklist.isCompleted) {
      stream = taskRepository.watchAllCompletedTasks();
    } else if (newChecklist.isTrash) {
      stream = taskRepository.watchTrashTasks();
    } else {
      stream = taskRepository.watchByChecklistId(newChecklist.id);
    }

    _currentTasksSubscription = stream.listen((tasks) {
      _currentTasks = tasks;
      notifyListeners();
    });
    unawaited(_loadViewPreference(newChecklist));
  }

  Stream<Task?> watchTaskById(int id) => taskRepository.watchById(id);

  Stream<List<Task>> watchAllTasks() => taskRepository.watchAllTasks();

  @override
  void dispose() {
    _currentTasksSubscription?.cancel();
    _calendarTasksSubscription?.cancel();
    _tagSubscription.cancel();
    _calendarChanges.dispose();
    super.dispose();
  }

  Future<Task?> getTaskByParentId(int id) =>
      taskRepository.selectActiveById(id);

  Future<List<Task>> getSubTasksByParentId(int parentId) =>
      taskRepository.selectByParentId(parentId);

  Future<Map<int, int>> getTaskCountsByChecklistIds(Iterable<int> ids) async {
    final counts = <int, int>{};
    for (final id in ids.toSet()) {
      final pref = await viewPreferenceRepository.findByChecklistId(id);

      counts[id] = await taskRepository.getTasksCount1(
        range: pref?.visibleRange,
        checklistId: id,
      );
    }
    return counts;
  }

  Future<Map<int, int>> getSmartListCounts() =>
      taskRepository.smartListCounts();

  Future<void> updateChecklist(
    Task task,
    int? newChecklistId, {
    int? columnId,
  }) async {
    if (newChecklistId == null) throw StateError('目标清单不能为空');
    await taskOrganizationManager.moveTreeToChecklist(
      task.id,
      newChecklistId,
      targetColumnId: columnId,
    );
  }

  Future<List<Task>> searchIncompleteTasks(String query) =>
      taskRepository.searchIncomplete(query);

  Future<List<Task>> searchTasks({
    required String query,
    required TaskVisibleRange statusFilter,
    required bool searchInText,
    required bool searchInSubtasks,
    required bool searchInNotes,
  }) => taskRepository.search(
    query: query,
    statusFilter: statusFilter,
    searchInText: searchInText,
    searchInSubtasks: searchInSubtasks,
    searchInNotes: searchInNotes,
  );

  Future<TaskMutationResult> deleteTask(Task task) async {
    try {
      if (currentChecklist != null && currentChecklist!.isTrash) {
        return await taskCommands.deletePermanently(task);
      }
      return await taskCommands.deleteTask(task);
    } catch (e) {
      throw TaskException('Failed to delete task: ${e.toString()}');
    }
  }

  Future<void> _loadViewPreference(ChecklistVO? checklist) async {
    if (checklist == null) return;
    final revision = _viewRevision;
    final stored = await viewPreferenceRepository.findByChecklistId(
      checklist.id,
    );
    if (currentChecklist?.id != checklist.id || revision != _viewRevision) {
      return;
    }
    _viewState = TaskViewState(
      viewMode: stored?.viewMode ?? TaskViewMode.list,
      groupBy:
          stored?.groupBy ??
          (checklist.isSmartList ? TaskGroupBy.date : TaskGroupBy.none),
      sortBy: stored?.sortBy ?? TaskSortBy.dueDate,
      visibleRange: stored?.visibleRange ?? TaskVisibleRange.undone,
    );
    notifyListeners();
  }

  Future<void> _saveViewPreference() async {
    final checklist = currentChecklist;
    if (checklist == null) return;
    final existing = await viewPreferenceRepository.findByChecklistId(
      checklist.id,
    );
    await viewPreferenceRepository.save(
      TaskViewPreference(
        checklistId: checklist.id,
        viewMode: _viewState.viewMode,
        groupBy: _viewState.groupBy,
        sortBy: _viewState.sortBy,
        visibleRange: _viewState.visibleRange,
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
    await taskCommands.setPinned(task, targetPinned);
    if (targetPinned) return;

    switch (_viewState.groupBy) {
      case TaskGroupBy.priority:
        await taskCommands.updatePriority(
          task,
          TaskPriority.values.firstWhere((item) => item.label == groupTitle),
        );
        return;
      case TaskGroupBy.tag:
        if (groupTitle == '无标签') {
          await taskCommands.updateTags(task, const []);
        } else {
          final tags = List<String>.from(task.tags)..remove(groupTitle);
          await taskCommands.updateTags(task, [groupTitle, ...tags]);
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
      await taskCommands.applyTaskSchedule(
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
    await taskCommands.applyTaskSchedule(
      task,
      TaskSchedule.fromTask(task).copyWith(time: newTime),
    );
  }

  Future<TaskCalendarViewData> loadCalendarTaskViewData({
    required List<DateTime> visibleDates,
    required Map<DateTime, int> rruleBatchLimit,
    int futureHorizonDays = 30,
  }) => taskCalendarProjectionService.calendarView(
    visibleDates: visibleDates,
    rruleBatchLimit: rruleBatchLimit,
    futureHorizonDays: futureHorizonDays,
  );
}
