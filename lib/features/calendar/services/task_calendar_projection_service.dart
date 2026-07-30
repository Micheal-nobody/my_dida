import 'package:my_dida/core/utils/rrule_util.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';

/// Service class for assembling calendar-specific task visualization maps.
class TaskCalendarProjectionService {
  TaskCalendarProjectionService({TaskTimeDomain? timeDomain})
    : _timeDomain = timeDomain ?? TaskTimeDomain();

  final TaskTimeDomain _timeDomain;
  TaskCalendarViewData buildCalendarTaskViewData({
    required List<Task> tasks,
    required List<DateTime> visibleDates,
    required Map<DateTime, int> rruleBatchLimit,
    int futureHorizonDays = 30,
  }) {
    final tasksMap = <DateTime, List<Task>>{};
    final allDayTasksForDates = <DateTime, List<Task>>{};
    final crossDayTasks = _buildCrossDayTasks(tasks, visibleDates);
    final crossDayTaskCountForDates = <DateTime, int>{};
    final rruleHasMore = <DateTime, bool>{};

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
        final point = _wallAnchor(task);
        if (point == null) continue;
        final date = DateTime(point.year, point.month, point.day);
        if (!date.isBefore(first) && !date.isAfter(horizon))
          projectionDates.add(date);
      }
    }

    for (final date in projectionDates) {
      final normalizedDate = DateTime(date.year, date.month, date.day);
      final tasksForDate = _buildTasksForDate(
        tasks: tasks,
        normalizedDate: normalizedDate,
        limit: rruleBatchLimit[normalizedDate] ?? 5,
      );

      tasksMap[normalizedDate] = tasksForDate.tasks;
      allDayTasksForDates[normalizedDate] = tasksForDate.tasks
          .where(
            (task) =>
                _shouldRenderInAllDaySection(task) && !_isCrossDayTask(task),
          )
          .toList();
      crossDayTaskCountForDates[normalizedDate] = crossDayTasks
          .where((task) => _doesCrossDayTaskOverlapDate(task, normalizedDate))
          .length;
      rruleHasMore[normalizedDate] = tasksForDate.hasMoreRRule;
    }

    return TaskCalendarViewData(
      tasksForDates: tasksMap,
      allDayTasksForDates: allDayTasksForDates,
      crossDayTasks: crossDayTasks,
      crossDayTaskCountForDates: crossDayTaskCountForDates,
      rruleHasMore: rruleHasMore,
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
      final point = _wallAnchor(task);
      if (point == null) {
        return false;
      }
      final taskDate = DateTime(point.year, point.month, point.day);
      return taskDate.isAtSameMomentAs(normalizedDate);
    }).toList();

    final rruleTasksForDate = <Task>[];
    for (final task in tasks) {
      final anchor = _wallAnchor(task);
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

      final instanceWall = DateTime.utc(
        normalizedDate.year,
        normalizedDate.month,
        normalizedDate.day,
        anchor.hour,
        anchor.minute,
      );
      final instanceAnchor = task.time.mode == TaskTimeMode.fixed
          ? _timeDomain.resolveAutomaticOccurrence(
              instanceWall,
              task.time.timezone,
            )
          : instanceWall;
      final instanceTime = task.time.scheduleKind == TaskScheduleKind.deadline
          ? TaskTime(
              endTime: instanceAnchor,
              timezone: task.time.timezone,
              isAllDay: task.isAllDay,
              isFloating: task.time.isFloating,
            )
          : TaskTime(
              startTime: instanceAnchor,
              endTime: instanceAnchor.add(
                task.time.endTime!.difference(task.time.startTime!),
              ),
              timezone: task.time.timezone,
              isAllDay: task.isAllDay,
              isFloating: task.time.isFloating,
            );
      final instance = task.copyWith(time: instanceTime);
      rruleTasksForDate.add(instance);
    }

    final combined = [
      ...baseTasksForDate,
      ...rruleTasksForDate,
    ].where((task) => !task.isDone).toList();

    final allDayTasks = combined.where((task) => task.isAllDay).toList();
    final timedNonRRuleTasks =
        combined.where((task) => task.rrule.isNone && !task.isAllDay).toList()
          ..sort(
            (a, b) => (a.startTime ?? DateTime(0)).compareTo(
              b.startTime ?? DateTime(0),
            ),
          );

    final timedRRuleTasks =
        combined.where((task) => !task.rrule.isNone && !task.isAllDay).toList()
          ..sort(
            (a, b) => (a.startTime ?? DateTime(0)).compareTo(
              b.startTime ?? DateTime(0),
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

  DateTime? _wallAnchor(Task task) {
    final value = task.time.scheduleKind == TaskScheduleKind.range
        ? task.time.startTime
        : task.time.endTime;
    if (value == null) return null;
    return task.time.mode == TaskTimeMode.fixed
        ? _timeDomain.utcToWall(value, task.time.timezone)
        : value;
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
              !task.isDone &&
              _isCrossDayTask(task) &&
              _doesTaskOverlapVisibleRange(
                task,
                firstVisibleDate,
                lastVisibleDate,
              ),
        )
        .toList()
      ..sort((a, b) {
        final startComparison = (a.startTime ?? DateTime(0)).compareTo(
          b.startTime ?? DateTime(0),
        );
        if (startComparison != 0) {
          return startComparison;
        }
        return a.id.compareTo(b.id);
      });
  }

  bool _shouldRenderInAllDaySection(Task task) {
    if (task.startTime == null) {
      return true;
    }

    return task.isAllDay;
  }

  bool _isCrossDayTask(Task task) {
    if (task.startTime == null || task.endTime == null) {
      return false;
    }

    final startTime = task.startTime!;
    final endTime = task.endTime!;
    final sameDay =
        startTime.year == endTime.year &&
        startTime.month == endTime.month &&
        startTime.day == endTime.day;
    final isCrossDay = !sameDay && endTime.isAfter(startTime);
    final isOver24Hours = endTime.difference(startTime).inHours > 24;
    return isCrossDay || isOver24Hours;
  }

  bool _doesTaskOverlapVisibleRange(
    Task task,
    DateTime firstVisibleDate,
    DateTime lastVisibleDate,
  ) {
    final startTime = task.startTime;
    final endTime = task.endTime;
    if (startTime == null || endTime == null) {
      return false;
    }

    final startDate = DateTime(startTime.year, startTime.month, startTime.day);
    final endDate = DateTime(endTime.year, endTime.month, endTime.day);
    return !startDate.isAfter(lastVisibleDate) &&
        !endDate.isBefore(firstVisibleDate);
  }

  bool _doesCrossDayTaskOverlapDate(Task task, DateTime normalizedDate) {
    final startTime = task.startTime;
    final endTime = task.endTime;
    if (startTime == null || endTime == null) {
      return false;
    }

    final startDate = DateTime(startTime.year, startTime.month, startTime.day);
    final endDate = DateTime(endTime.year, endTime.month, endTime.day);
    return !normalizedDate.isBefore(startDate) &&
        !normalizedDate.isAfter(endDate);
  }
}

class _TasksForDateResult {
  const _TasksForDateResult({required this.tasks, required this.hasMoreRRule});

  final List<Task> tasks;
  final bool hasMoreRRule;
}
