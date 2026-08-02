import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';

void main() {
  group('TaskCalendarProjectionService', () {
    late TaskCalendarProjectionService projectionService;

    setUp(() {
      projectionService = TaskCalendarProjectionService(
        repository: TaskRepository(),
      );
    });

    test('buildCalendarTaskViewData expands recurring tasks and paginates', () {
      final baseDate = DateTime(2026, 4, 12, 9);
      final recurringTasks = List.generate(6, (index) {
        final task = Task(
          name: 'Recurring $index',
          startTime: baseDate.add(Duration(minutes: index)),
          rrule: RepeatPattern.parse('FREQ=DAILY'),
        )..id = index + 1;
        return task;
      });

      final data = projectionService.buildCalendarTaskViewData(
        tasks: recurringTasks,
        visibleDates: [DateTime(2026, 4, 13)],
        rruleBatchLimit: {DateTime(2026, 4, 13): 5},
      );

      expect(data.tasksForDates[DateTime(2026, 4, 13)]?.length, 5);
      expect(data.rruleHasMore[DateTime(2026, 4, 13)], isTrue);
    });

    test('只有截止时间的非全天任务不进入全天区域', () {
      final date = DateTime(2026, 4, 13);
      final timedTask = Task(name: '定时任务', endTime: DateTime(2026, 4, 13, 9))
        ..id = 1;
      final allDayTask = Task(name: '全天任务', isAllDay: true, endTime: date)
        ..id = 2;

      final data = projectionService.buildCalendarTaskViewData(
        tasks: [timedTask, allDayTask],
        visibleDates: [date],
        rruleBatchLimit: const {},
      );

      expect(data.tasksForDates[date], containsAll([timedTask, allDayTask]));
      expect(data.allDayTasksForDates[date], [allDayTask]);
    });
  });
}
