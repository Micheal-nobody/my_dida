import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';

enum TaskVisibleRange { all, undone, done }

/// 汇集无副作用的任务读取、搜索和投影能力。
class TaskQuery {
  const TaskQuery({
    required TaskRepository repository,
    required TaskCalendarProjectionService calendarProjection,
  }) : _repository = repository,
       _calendarProjection = calendarProjection;

  final TaskRepository _repository;
  final TaskCalendarProjectionService _calendarProjection;

  Future<Task?> byId(int id) => _repository.selectActiveById(id);

  Future<List<Task>> byIds(List<int> ids) async {
    final tasks = <Task>[];
    for (final id in ids) {
      final task = await byId(id);
      if (task != null) tasks.add(task);
    }
    return tasks;
  }

  Future<Map<int, int>> countsByChecklistIds(Iterable<int> ids) async {
    final counts = <int, int>{};
    for (final id in ids.toSet()) {
      counts[id] = (await _repository.getTasksByChecklistId(id)).length;
    }
    return counts;
  }

  Future<Map<int, int>> smartListCounts() async => {
    AppConstants.todayCheckList.id: await _repository.getTodayTasksCount(),
    AppConstants.tomorrowCheckList.id: await _repository
        .getTomorrowTasksCount(),
    AppConstants.nextSevenDaysCheckList.id: await _repository
        .getNext7DaysTasksCount(),
    AppConstants.allCheckList.id: await _repository
        .getAllIncompleteTasksCount(),
    AppConstants.completedCheckList.id: await _repository
        .getAllCompletedTasksCount(),
    AppConstants.trashCheckList.id: await _repository.getTrashTasksCount(),
  };

  Future<List<Task>> searchIncomplete(String query) async {
    final tasks =
        (await _repository.getAllData()).where((task) => !task.isDone).toList()
          ..sort((a, b) => b.id.compareTo(a.id));
    if (query.isEmpty) return tasks.take(10).toList();
    final normalized = query.toLowerCase();
    return tasks
        .where(
          (task) =>
              task.name.toLowerCase().contains(normalized) ||
              task.description.toLowerCase().contains(normalized),
        )
        .toList();
  }

  Future<List<Task>> search({
    required String query,
    required TaskVisibleRange statusFilter,
    required bool searchInText,
    required bool searchInSubtasks,
    required bool searchInNotes,
  }) async {
    if (query.isEmpty) return [];
    final tasks = await _repository.getAllData()
      ..sort((a, b) => b.id.compareTo(a.id));
    final normalized = query.toLowerCase();
    return tasks.where((task) {
      if (statusFilter == TaskVisibleRange.undone && task.isDone) return false;
      if (statusFilter == TaskVisibleRange.done && !task.isDone) return false;
      final searchAll = !searchInText && !searchInSubtasks && !searchInNotes;
      if ((searchInText || searchAll) &&
          task.name.toLowerCase().contains(normalized)) {
        return true;
      }
      if ((searchInNotes || searchAll) &&
          task.description.toLowerCase().contains(normalized)) {
        return true;
      }
      return (searchInSubtasks || searchAll) &&
          task.checkpoints.any(
            (checkpoint) => checkpoint.name.toLowerCase().contains(normalized),
          );
    }).toList();
  }

  Future<TaskCalendarViewData> calendarView({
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
    final tasks = await _repository.getTasksForDateRange(
      visibleDates.first,
      visibleDates.last.add(Duration(days: futureHorizonDays)),
    );
    return _calendarProjection.buildCalendarTaskViewData(
      tasks: tasks,
      visibleDates: visibleDates,
      rruleBatchLimit: rruleBatchLimit,
      futureHorizonDays: futureHorizonDays,
    );
  }
}
