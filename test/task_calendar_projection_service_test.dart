import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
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
          initialTime: TaskTime.fromWallClock(
            startTime: baseDate.add(Duration(minutes: index)),
          ),
          rrule: RepeatPattern.parse('FREQ=DAILY'),
        )..id = index + 1;
        return task;
      });

      final data = projectionService.buildCalendarTaskViewData(
        tasks: recurringTasks,
        visibleDates: [DateTime(2026, 4, 13)],
        rruleBatchLimit: {DateTime(2026, 4, 13): 5},
      );

      final day = data.days[DateTime(2026, 4, 13)]!;
      expect(day.timedTasks, hasLength(5));
      expect(day.rruleHasMore, isTrue);
    });

    test('非全天时间点任务不进入全天区域', () {
      final date = DateTime(2026, 4, 13);
      final timedTask = Task(
        name: '定时任务',
        initialTime: TaskTime.fromWallClock(
          startTime: DateTime(2026, 4, 13, 9),
        ),
      )..id = 1;
      final allDayTask = Task(
        name: '全天任务',
        initialTime: TaskTime(startTime: date, isAllDay: true),
      )..id = 2;

      final data = projectionService.buildCalendarTaskViewData(
        tasks: [timedTask, allDayTask],
        visibleDates: [date],
        rruleBatchLimit: const {},
      );

      expect(data.days[date]!.timedTasks, [timedTask]);
      expect(data.days[date]!.allDayTasks, [allDayTask]);
    });

    test('投影保留已完成任务，由页面配置决定是否展示', () {
      final date = DateTime(2026, 4, 13);
      final completed = Task(
        name: '已完成',
        initialTime: TaskTime.fromWallClock(
          startTime: DateTime(2026, 4, 13, 9),
        ),
        isDone: true,
      )..id = 1;

      final data = projectionService.buildCalendarTaskViewData(
        tasks: [completed],
        visibleDates: [date],
        rruleBatchLimit: const {},
      );

      expect(data.days[date]!.timedTasks, [completed]);
    });

    test('跨日任务使用可复用 lane 并输出稳定布局', () {
      final dates = List.generate(4, (index) => DateTime(2026, 4, 13 + index));
      final first = Task(
        name: '前两天',
        initialTime: TaskTime(
          startTime: dates[0],
          endTime: dates[1],
          isAllDay: true,
        ),
      )..id = 1;
      final overlap = Task(
        name: '重叠',
        initialTime: TaskTime(
          startTime: dates[1],
          endTime: dates[2],
          isAllDay: true,
        ),
      )..id = 2;
      final reusable = Task(
        name: '后两天',
        initialTime: TaskTime(
          startTime: dates[2],
          endTime: dates[3],
          isAllDay: true,
        ),
      )..id = 3;

      final data = projectionService.buildCalendarTaskViewData(
        tasks: [first, overlap, reusable],
        visibleDates: dates,
        rruleBatchLimit: const {},
      );

      expect(data.crossDayLaneCount, 2);
      expect(data.crossDayLayout.map((item) => item.lane), [0, 1, 0]);
      expect(
        data.crossDayLayout.map((item) => (item.startColumn, item.endColumn)),
        [(0, 1), (1, 2), (2, 3)],
      );
    });
  });
}
