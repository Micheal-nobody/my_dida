import 'package:my_dida/core/utils/rrule_util.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';

/// Service class for assembling calendar-specific task visualization maps.
class TaskCalendarProjectionService {
  TaskCalendarProjectionService({
    required TaskRepository repository,
    TaskScheduleDomain? scheduleDomain,
  }) : _repository = repository,
       _scheduleDomain = scheduleDomain ?? TaskScheduleDomain();

  final TaskRepository _repository;
  final TaskScheduleDomain _scheduleDomain;

  Future<TaskCalendarViewData> calendarView({
    required List<DateTime> visibleDates,
    required Map<DateTime, int> rruleBatchLimit,
    int futureHorizonDays = 30,
  }) async {
    if (visibleDates.isEmpty) {
      return TaskCalendarViewData();
    }
    final tasks = await _repository.selectTasksByDateRange(
      visibleDates.first,
      visibleDates.last.add(Duration(days: futureHorizonDays)),
    );
    return buildCalendarTaskViewData(
      tasks: tasks,
      visibleDates: visibleDates,
      rruleBatchLimit: rruleBatchLimit,
      futureHorizonDays: futureHorizonDays,
    );
  }

  TaskCalendarViewData buildCalendarTaskViewData({
    required List<Task> tasks,
    required List<DateTime> visibleDates,
    required Map<DateTime, int> rruleBatchLimit,
    int futureHorizonDays = 30,
  }) {
    final days = <DateTime, CalendarTaskDayData>{};
    final crossDayTasks = _buildCrossDayTasks(tasks, visibleDates);
    final crossDayLayout = _layoutCrossDayTasks(crossDayTasks, visibleDates);

    final projectionDates = <DateTime>{
      ...visibleDates.map((date) => DateTime(date.year, date.month, date.day)),
    };
    if (visibleDates.isNotEmpty) {
      final first = DateTime(
        visibleDates.first.year,
        visibleDates.first.month,
        visibleDates.first.day,
      );
      final horizon = DateTime(
        visibleDates.last.year,
        visibleDates.last.month,
        visibleDates.last.day,
      ).add(Duration(days: futureHorizonDays));
      for (final task in tasks) {
        final point = _scheduleDomain.wallAnchor(TaskSchedule.fromTask(task));
        if (point == null) {
          continue;
        }
        final date = DateTime(point.year, point.month, point.day);
        if (!date.isBefore(first) && !date.isAfter(horizon)) {
          projectionDates.add(date);
        }
      }
    }

    for (final date in projectionDates) {
      final normalizedDate = DateTime(date.year, date.month, date.day);
      final tasksForDate = _buildTasksForDate(
        tasks: tasks,
        normalizedDate: normalizedDate,
        limit: rruleBatchLimit[normalizedDate] ?? 5,
      );

      final singleDayTasks = tasksForDate.tasks.where(
        (task) => !_scheduleDomain.isCrossDay(TaskSchedule.fromTask(task)),
      );
      days[normalizedDate] = CalendarTaskDayData(
        timedTasks: singleDayTasks.where((task) => !task.isAllDay),
        allDayTasks: singleDayTasks.where((task) => task.isAllDay),
        rruleHasMore: tasksForDate.hasMoreRRule,
      );
    }

    return TaskCalendarViewData(
      days: days,
      crossDayLayout: crossDayLayout,
      crossDayLaneCount: crossDayLayout.fold(
        0,
        (count, item) => count > item.lane + 1 ? count : item.lane + 1,
      ),
    );
  }

  _TasksForDateResult _buildTasksForDate({
    required List<Task> tasks,
    required DateTime normalizedDate,
    required int limit,
  }) {
    final baseTasksForDate = tasks.where((task) {
      if (!task.rrule.isNone) {
        return false;
      }
      final point = _scheduleDomain.wallAnchor(TaskSchedule.fromTask(task));
      if (point == null) {
        return false;
      }
      final taskDate = DateTime(point.year, point.month, point.day);
      return taskDate.isAtSameMomentAs(normalizedDate);
    }).toList();

    final rruleTasksForDate = <Task>[];
    for (final task in tasks) {
      final schedule = TaskSchedule.fromTask(task);
      final anchor = _scheduleDomain.wallAnchor(schedule);
      if (task.rrule.isNone || anchor == null) {
        continue;
      }

      final occurrences = RRuleUtil.getOccurrencesInRange(
        anchor,
        task.rrule.toRRuleString() ?? '',
        normalizedDate,
        normalizedDate.add(const Duration(days: 1)),
      );

      if (!occurrences.any((date) => date.isAtSameMomentAs(normalizedDate))) {
        continue;
      }

      final instanceTime = _scheduleDomain.projectOccurrence(
        schedule,
        normalizedDate,
      );
      final instance = task.copyWith(time: instanceTime);
      rruleTasksForDate.add(instance);
    }

    final combined = [...baseTasksForDate, ...rruleTasksForDate];

    final allDayTasks = combined.where((task) => task.isAllDay).toList();
    final timedNonRRuleTasks =
        combined.where((task) => task.rrule.isNone && !task.isAllDay).toList()
          ..sort(
            (a, b) => (a.scheduleAnchor ?? DateTime(0)).compareTo(
              b.scheduleAnchor ?? DateTime(0),
            ),
          );

    final timedRRuleTasks =
        combined.where((task) => !task.rrule.isNone && !task.isAllDay).toList()
          ..sort(
            (a, b) => (a.scheduleAnchor ?? DateTime(0)).compareTo(
              b.scheduleAnchor ?? DateTime(0),
            ),
          );

    return _TasksForDateResult(
      tasks: [
        ...allDayTasks,
        ...timedNonRRuleTasks,
        ...timedRRuleTasks.take(limit),
      ],
      hasMoreRRule: timedRRuleTasks.length > limit,
    );
  }

  List<Task> _buildCrossDayTasks(
    List<Task> tasks,
    List<DateTime> visibleDates,
  ) {
    if (visibleDates.isEmpty) {
      return const [];
    }

    final normalizedVisibleDates = visibleDates
        .map((date) => DateTime(date.year, date.month, date.day))
        .toList();
    final firstVisibleDate = normalizedVisibleDates.first;
    final lastVisibleDate = normalizedVisibleDates.last;

    return tasks
        .where(
          (task) =>
              _scheduleDomain.isCrossDay(TaskSchedule.fromTask(task)) &&
              _scheduleDomain.overlapsDateRange(
                TaskSchedule.fromTask(task),
                firstVisibleDate,
                lastVisibleDate,
              ),
        )
        .toList()
      ..sort((a, b) {
        final startComparison = (a.scheduleAnchor ?? DateTime(0)).compareTo(
          b.scheduleAnchor ?? DateTime(0),
        );
        if (startComparison != 0) {
          return startComparison;
        }
        return a.id.compareTo(b.id);
      });
  }

  List<CalendarCrossDayTaskLayout> _layoutCrossDayTasks(
    List<Task> tasks,
    List<DateTime> visibleDates,
  ) {
    final dates = visibleDates
        .map((date) => DateTime(date.year, date.month, date.day))
        .toList();
    final laneEndColumns = <int>[];
    final result = <CalendarCrossDayTaskLayout>[];

    for (final task in tasks) {
      final schedule = TaskSchedule.fromTask(task);
      final (start, end) = _scheduleDomain.wallRange(schedule)!;
      final startDate = DateTime(start.year, start.month, start.day);
      final endDate = DateTime(end.year, end.month, end.day);
      final startColumn = dates.indexWhere((date) => !date.isBefore(startDate));
      final endColumn = dates.lastIndexWhere((date) => !date.isAfter(endDate));
      if (startColumn < 0 || endColumn < startColumn) continue;

      var lane = laneEndColumns.indexWhere((lastEnd) => lastEnd < startColumn);
      if (lane < 0) {
        lane = laneEndColumns.length;
        laneEndColumns.add(endColumn);
      } else {
        laneEndColumns[lane] = endColumn;
      }
      result.add(
        CalendarCrossDayTaskLayout(
          task: task,
          startColumn: startColumn,
          endColumn: endColumn,
          lane: lane,
        ),
      );
    }
    return result;
  }
}

class _TasksForDateResult {
  const _TasksForDateResult({required this.tasks, required this.hasMoreRRule});

  final List<Task> tasks;
  final bool hasMoreRRule;
}
