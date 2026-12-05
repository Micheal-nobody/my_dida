import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/core/utils/task_filter.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_view_preference.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/repositories/checklist_view_preference_repository.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_column_group.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_grouping_service.dart';
import 'package:my_dida/features/tasks/services/task_trash_service.dart';

class TaskPageViewState {
  TaskPageViewState({
    this.viewMode = ChecklistViewMode.list,
    this.groupBy = ChecklistGroupMode.date,
    this.sortBy = ChecklistSortMode.dueDate,
    this.visibleRange = TaskVisibleRange.undone,
  });

  ChecklistViewMode viewMode;
  ChecklistGroupMode groupBy;
  ChecklistSortMode sortBy;

  TaskVisibleRange visibleRange;

  factory TaskPageViewState.fromChecklistVO(ChecklistVO checklistVO) {
    final preference = ChecklistViewPreference.defaultsFor(checklistVO);
    return TaskPageViewState(
      viewMode: preference.viewMode,
      sortBy: preference.sortMode,
      groupBy: preference.groupMode,
      visibleRange: preference.visibleRange,
    );
  }

  bool setFromChecklistVO(ChecklistVO checklistVO) {
    final previous = (viewMode, groupBy, sortBy, visibleRange);
    final preference = ChecklistViewPreference.defaultsFor(checklistVO);
    viewMode = preference.viewMode;
    groupBy = preference.groupMode;
    sortBy = preference.sortMode;
    visibleRange = preference.visibleRange;
    return previous != (viewMode, groupBy, sortBy, visibleRange);
  }

  bool setFromPreference(ChecklistViewPreference preference) {
    final previous = (viewMode, groupBy, sortBy, visibleRange);
    viewMode = preference.viewMode;
    groupBy = preference.groupMode;
    sortBy = preference.sortMode;
    visibleRange = preference.visibleRange;
    return previous != (viewMode, groupBy, sortBy, visibleRange);
  }

  bool updateViewMode(ChecklistViewMode value) =>
      _replace(current: viewMode, next: value, assign: () => viewMode = value);

  bool updateGroupBy(ChecklistGroupMode value) =>
      _replace(current: groupBy, next: value, assign: () => groupBy = value);

  bool updateSortBy(ChecklistSortMode value) =>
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

class TaskPageProvider with ChangeNotifier {
  TaskPageProvider({
    required this.taskRepository,
    required this.viewPreferenceRepository,
    required this.groupingService,
    required this.trashService,
    required ChecklistVO currentChecklist,
    required List<ChecklistVO> allChecklists,
  }) : _currentChecklist = currentChecklist,
       _allChecklists = allChecklists,
       pageViewState = TaskPageViewState.fromChecklistVO(currentChecklist) {
    _tagSubscription = taskRepository.watchAllTags().listen((tags) {
      _allTags = tags.expand((items) => items).toSet().toList();
      if (pageViewState.groupBy == ChecklistGroupMode.tag) notifyListeners();
    });
    unawaited(updateCurChecklist(currentChecklist));
  }

  // 依赖的无状态类
  final TaskRepository taskRepository;
  final ChecklistViewPreferenceRepository viewPreferenceRepository;

  final TaskGroupingService groupingService;
  final TaskTrashService trashService;

  List<Task> _currentTasks = [];
  List<String> _allTags = [];
  final Set<int> _selectedTaskIds = <int>{};
  ChecklistVO _currentChecklist;
  List<ChecklistVO> _allChecklists;

  late final TaskPageViewState pageViewState;
  StreamSubscription<List<Task>>? _currentTasksSubscription;
  late final StreamSubscription<List<List<String>>> _tagSubscription;
  Future<void> _preferenceWrites = Future<void>.value();
  int _selectionRevision = 0;

  List<Task> get currentTasks => List.unmodifiable(_currentTasks);

  List<String> get allTags => List.unmodifiable(_allTags);

  TaskPageViewState get viewState => pageViewState;

  ChecklistVO get currentChecklist => _currentChecklist;

  List<ChecklistVO> get allChecklists => List.unmodifiable(_allChecklists);

  bool get canDragCurrentTasks => currentChecklist.isTrash != true;

  bool get isSelectionMode => _selectedTaskIds.isNotEmpty;

  int get selectedTaskCount => _selectedTaskIds.length;

  bool isSelected(int taskId) => _selectedTaskIds.contains(taskId);

  void startSelection(int taskId) {
    if (!_currentTasks.any((task) => task.id == taskId)) return;
    _selectedTaskIds
      ..clear()
      ..add(taskId);
    notifyListeners();
  }

  void toggleSelection(int taskId) {
    if (!_currentTasks.any((task) => task.id == taskId)) return;
    if (!_selectedTaskIds.add(taskId)) _selectedTaskIds.remove(taskId);
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedTaskIds.isEmpty) return;
    _selectedTaskIds.clear();
    notifyListeners();
  }

  List<Task> selectedTasksIn(Iterable<Task> orderedTasks) => orderedTasks
      .where((task) => _selectedTaskIds.contains(task.id))
      .toList(growable: false);

  void setViewMode(ChecklistViewMode val) {
    if (pageViewState.updateViewMode(val)) {
      notifyListeners();
      _saveViewPreference();
    }
  }

  void setGroupBy(ChecklistGroupMode val) {
    if (pageViewState.updateGroupBy(val)) {
      notifyListeners();
      _saveViewPreference();
    }
  }

  void setSortBy(ChecklistSortMode val) {
    if (pageViewState.updateSortBy(val)) {
      notifyListeners();
      _saveViewPreference();
    }
  }

  void setVisibleRange(TaskVisibleRange val) {
    if (_currentChecklist.isCompleted || _currentChecklist.isTrash) return;
    if (pageViewState.updateVisibleRange(val)) {
      notifyListeners();
      _saveViewPreference();
    }
  }

  Future<void> updateChecklistState(
    ChecklistVO? newChecklist,
    List<ChecklistVO> newAllChecklists,
  ) async {
    final nextChecklist = newChecklist ?? AppConstants.todayCheckList;
    final checklistChanged = nextChecklist != _currentChecklist;
    final allChecklistsChanged = !listEquals(newAllChecklists, _allChecklists);
    _allChecklists = newAllChecklists;
    if (checklistChanged) {
      await updateCurChecklist(nextChecklist);
    } else if (allChecklistsChanged) {
      notifyListeners();
    }
  }

  Future<void> updateCurChecklist(ChecklistVO? newChecklist) async {
    final revision = ++_selectionRevision;
    _selectedTaskIds.clear();
    _currentChecklist = newChecklist ?? AppConstants.todayCheckList;
    final previousSubscription = _currentTasksSubscription;
    if (previousSubscription != null) await previousSubscription.cancel();
    if (revision != _selectionRevision) return;
    _currentTasks = [];

    pageViewState.setFromChecklistVO(_currentChecklist);
    notifyListeners();

    _currentTasksSubscription = _tasksFor(_currentChecklist).listen((tasks) {
      if (revision != _selectionRevision) return;
      _currentTasks = tasks;
      final currentIds = tasks.map((task) => task.id).toSet();
      _selectedTaskIds.removeWhere((id) => !currentIds.contains(id));
      notifyListeners();
    });
    unawaited(_loadViewPreference(_currentChecklist, revision));
  }

  Stream<List<Task>> _tasksFor(ChecklistVO checklist) {
    if (checklist.isToday) return taskRepository.watchTodayTasks();
    if (checklist.isTomorrow) return taskRepository.watchTomorrowTasks();
    if (checklist.isNextSevenDays) return taskRepository.watchNext7DaysTasks();
    if (checklist.isAll) return taskRepository.watchAllIncompleteTasks();
    if (checklist.isCompleted) return taskRepository.watchAllCompletedTasks();
    if (checklist.isTrash) return taskRepository.watchTrashTasks();
    return taskRepository.watchByChecklistId(checklist.id);
  }

  Future<void> _loadViewPreference(ChecklistVO checklist, int revision) async {
    final stored = await viewPreferenceRepository.findByChecklistId(
      checklist.id,
    );
    if (stored == null || revision != _selectionRevision) return;
    if (pageViewState.setFromPreference(stored)) notifyListeners();
  }

  void _saveViewPreference() {
    final snapshot = ChecklistViewPreference(
      checklistId: _currentChecklist.id,
      viewMode: pageViewState.viewMode,
      groupMode: pageViewState.groupBy,
      sortMode: pageViewState.sortBy,
      visibleRange: pageViewState.visibleRange,
    );
    _preferenceWrites = _preferenceWrites.then((_) async {
      final existing = await viewPreferenceRepository.findByChecklistId(
        snapshot.checklistId,
      );
      snapshot.id = existing?.id ?? Isar.autoIncrement;
      await viewPreferenceRepository.save(snapshot);
    });
  }

  Map<String, List<Task>> getGroupedCurrentTasks() {
    final filtered = _filterVisible(_currentTasks);
    _sortTasksForView(filtered);
    return TaskFilter.groupTasks(
      filtered,
      pageViewState.groupBy,
      _allChecklists,
      allTags: _allTags,
    );
  }

  List<TaskColumnGroup> getPhysicalTaskGroups(List<ChecklistColumn> columns) {
    if (_currentChecklist.isSmartList) return const [];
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

  List<Task> orderedVisibleTasks(List<ChecklistColumn> columns) {
    if (viewState.viewMode == ChecklistViewMode.kanban &&
        viewState.groupBy == ChecklistGroupMode.none) {
      return getPhysicalTaskGroups(
        columns,
      ).expand((group) => group.tasks).toList(growable: false);
    }
    return getGroupedCurrentTasks().values
        .expand((tasks) => tasks)
        .toList(growable: false);
  }

  List<Task> childrenOf(Task parent) {
    final children = _currentTasks
        .where((task) => task.parentTaskId == parent.id)
        .toList();
    _sortTasksForView(children);
    return children;
  }

  List<Task> _filterVisible(List<Task> source) {
    if (_currentChecklist.isCompleted || _currentChecklist.isTrash) {
      return List<Task>.from(source);
    }
    if (pageViewState.visibleRange == TaskVisibleRange.undone) {
      return source.where((task) => !task.isDone).toList();
    }
    if (pageViewState.visibleRange == TaskVisibleRange.done) {
      return source.where((task) => task.isDone).toList();
    }
    return List<Task>.from(source);
  }

  void _sortTasksForView(List<Task> tasks) {
    if (pageViewState.sortBy == ChecklistSortMode.custom) {
      tasks.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return;
    }
    TaskFilter.sortTasks(tasks, pageViewState.sortBy);
  }

  Future<void> moveTaskToGroup(
    Task task, {
    required String groupTitle,
    int? columnId,
    int targetIndex = 0,
  }) async {
    final target = groupingService.resolveTarget(
      mode: viewState.groupBy,
      title: groupTitle,
      currentChecklistId: _currentChecklist.id,
      checklists: _allChecklists,
      columnId: columnId,
      index: targetIndex,
    );
    await groupingService.move(task.id, target);
  }

  Future<TaskMutationResult> deleteTask(Task task) async {
    try {
      if (_currentChecklist.isTrash) {
        return await trashService.deletePermanently(task.id);
      }
      return await trashService.moveToTrash(task.id);
    } catch (error) {
      throw TaskException('删除任务失败：$error');
    }
  }

  @override
  void dispose() {
    _selectionRevision++;
    _currentTasksSubscription?.cancel();
    _tagSubscription.cancel();
    super.dispose();
  }
}
