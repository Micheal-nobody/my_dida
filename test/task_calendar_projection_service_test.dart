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
          initialTime: TaskTime(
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
        initialTime: TaskTime(startTime: DateTime(2026, 4, 13, 9)),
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
        initialTime: TaskTime(startTime: DateTime(2026, 4, 13, 9)),
        isDone: true,
      )..id = 1;

      final data = projectionService.buildCalendarTaskViewData(
        tasks: [completed],
        visibleDates: [date],
        rruleBatchLimit: const {},
      );

      expect(data.days[date]!.timedTasks, [completed]);
    });

    test('同日时间段任务不进入时间轴分组', () {
      final date = DateTime(2026, 4, 13);
      final rangeTask = Task(
        name: '时间段任务',
        initialTime: TaskTime(
          startTime: DateTime(2026, 4, 13, 9),
          endTime: DateTime(2026, 4, 13, 11),
        ),
      )..id = 1;

      final data = projectionService.buildCalendarTaskViewData(
        tasks: [rangeTask],
        visibleDates: [date],
        rruleBatchLimit: const {},
      );

      expect(data.days[date]!.timedTasks, isEmpty);
      expect(data.days[date]!.allDayTasks, isEmpty);
    });

    test('跨日全天时间段任务不出现在任何日期', () {
      final dates = List.generate(3, (index) => DateTime(2026, 4, 13 + index));
      final rangeTask = Task(
        name: '跨日任务',
        initialTime: TaskTime(
          startTime: dates[0],
          endTime: dates[2],
          isAllDay: true,
        ),
      )..id = 1;

      final data = projectionService.buildCalendarTaskViewData(
        tasks: [rangeTask],
        visibleDates: dates,
        rruleBatchLimit: const {},
      );

      for (final date in dates) {
        expect(data.days[date]!.allDayTasks, isEmpty);
        expect(data.days[date]!.timedTasks, isEmpty);
      }
    });

    test('重复时间段任务在发生日期不生成条目且不占用分页额度', () {
      final date = DateTime(2026, 4, 14);
      final rangeRecurring = List.generate(
        6,
        (index) => Task(
          name: '重复时间段 $index',
          initialTime: TaskTime(
            startTime: DateTime(2026, 4, 13, 9),
            endTime: DateTime(2026, 4, 13, 11),
          ),
          rrule: RepeatPattern.parse('FREQ=DAILY'),
        )..id = index + 1,
      );
      final pointRecurring = Task(
        name: '重复时间点',
        initialTime: TaskTime(startTime: DateTime(2026, 4, 13, 21)),
        rrule: RepeatPattern.parse('FREQ=DAILY'),
      )..id = 100;

      final data = projectionService.buildCalendarTaskViewData(
        tasks: [...rangeRecurring, pointRecurring],
        visibleDates: [date],
        rruleBatchLimit: {date: 5},
      );

      final day = data.days[date]!;
      expect(day.timedTasks, hasLength(1));
      expect(day.timedTasks.single.name, '重复时间点');
      expect(day.timedTasks.single.endTime, isNull);
      expect(day.rruleHasMore, isFalse);
    });
  });
}
