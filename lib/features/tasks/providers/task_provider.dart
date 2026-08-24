import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/checklist/repositories/checklist_view_preference_repository.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';

class TaskProvider with ChangeNotifier {
  TaskProvider({
    required this.taskRepository,
    required this.viewPreferenceRepository,
    required this.taskCalendarProjectionService,
  }) {
    _tagSubscription = taskRepository.watchAllTags().listen((event) {
      globalTags = event.expand((tags) => tags).toSet().toList();
      notifyListeners();
    });

    _calendarTasksSubscription = taskRepository.watchAllTasks().listen((tasks) {
      _tasks = tasks;
      _calendarChanges.notifyListeners();
      notifyListeners();
    });
  }

  final TaskRepository taskRepository;
  final ChecklistViewPreferenceRepository viewPreferenceRepository;
  final TaskCalendarProjectionService taskCalendarProjectionService;

  List<Task> _tasks = [];
  StreamSubscription<List<Task>>? _calendarTasksSubscription;

  final ChangeNotifier _calendarChanges = ChangeNotifier();

  List<String> globalTags = const [];
  late final StreamSubscription<List<List<String>>> _tagSubscription;

  List<Task> get tasks => _tasks;

  Listenable get calendarChanges => _calendarChanges;

  Future<Task?> getById(int taskId) async {
    return taskRepository.selectById(taskId);
  }

  Stream<List<Task>> watchAllTasks() => taskRepository.watchAllTasks();

  @override
  void dispose() {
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
        range: pref?.visibleRange ?? TaskVisibleRange.undone,
        checklistId: id,
      );
    }
    return counts;
  }

  Future<Map<int, int>> getSmartListCounts() =>
      taskRepository.smartListCounts();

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
