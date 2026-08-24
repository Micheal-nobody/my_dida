import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/calendar/models/calendar_page_config.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/calendar/providers/calendar_page_provider.dart';
import 'package:my_dida/features/calendar/services/calendar_data_sources.dart';
import 'package:my_dida/features/habits/models/check_in_policy.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';

class _TaskSource extends ChangeNotifier implements CalendarTaskSource {
  _TaskSource(this.data);

  TaskCalendarViewData data;

  @override
  Future<TaskCalendarViewData> loadCalendarTaskViewData({
    required List<DateTime> visibleDates,
    required Map<DateTime, int> rruleBatchLimit,
    int futureHorizonDays = 30,
  }) async => data;
}

class _HabitSource extends ChangeNotifier implements CalendarHabitSource {
  _HabitSource(this.habits);

  @override
  final List<Habit> habits;

  @override
  bool isTodayCompleted(Habit habit) => false;
}

Future<void> _waitUntilLoaded(CalendarPageProvider provider) async {
  final stopwatch = Stopwatch()..start();
  while (provider.state.isLoading && stopwatch.elapsedMilliseconds < 2000) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late Isar isar;
  late Directory tempDir;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await getIt.reset();

    tempDir = await Directory.systemTemp.createTemp(
      'my_dida_calendar_provider_test_',
    );
    isar = await Isar.open(
      [CalendarPageConfigSchema],
      directory: tempDir.path,
      name: 'calendar_provider_test_${DateTime.now().microsecondsSinceEpoch}',
    );

    getIt.registerSingleton<Isar>(isar);
  });

  tearDown(() async {
    await getIt.reset();
    await isar.close(deleteFromDisk: true);
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('CalendarPageProvider configuration tests', () {
    test('Should initialize with default config', () async {
      final provider = CalendarPageProvider();
      // wait for async _loadConfig to complete in constructor (needs a small delay or pump)
      await Future.delayed(const Duration(milliseconds: 100));

      expect(provider.config.showCompletedTasks, true);
      expect(provider.config.visibleMode, CalendarVisibleMode.all);
      expect(provider.config.visibleChecklistIds, isEmpty);
      expect(provider.config.viewMode, CalendarViewMode.threeDay);
    });

    test('Should update config and persist it in Isar', () async {
      final provider = CalendarPageProvider();
      await Future.delayed(const Duration(milliseconds: 100));

      await provider.updateConfig(
        showCompletedTasks: false,
        visibleMode: CalendarVisibleMode.custom,
        visibleChecklistIds: [1, 2, 3],
        viewMode: CalendarViewMode.week,
      );

      expect(provider.config.showCompletedTasks, false);
      expect(provider.config.visibleMode, CalendarVisibleMode.custom);
      expect(provider.config.visibleChecklistIds, [1, 2, 3]);
      expect(provider.config.viewMode, CalendarViewMode.week);

      // Verify it's persisted in the database
      final persisted = await isar.calendarPageConfigs.where().findFirst();
      expect(persisted, isNotNull);
      expect(persisted!.showCompletedTasks, false);
      expect(persisted.visibleMode, CalendarVisibleMode.custom);
      expect(persisted.visibleChecklistIds, [1, 2, 3]);
      expect(persisted.viewMode, CalendarViewMode.week);
    });

    test('切换到月视图时应立即通知页面刷新', () async {
      final provider = CalendarPageProvider();
      await Future.delayed(const Duration(milliseconds: 100));
      var notificationCount = 0;
      provider.addListener(() => notificationCount++);

      await provider.updateConfig(viewMode: CalendarViewMode.month);

      expect(provider.config.viewMode, CalendarViewMode.month);
      expect(notificationCount, 1);
    });

    test('页面配置决定是否显示已完成任务', () async {
      final date = DateTime(2026, 4, 13);
      final completed = Task(
        name: '已完成',
        initialTime: TaskTime.fromWallClock(
          startTime: DateTime(2026, 4, 13, 9),
        ),
        isDone: true,
      );
      final provider = CalendarPageProvider();
      provider.updateDependencies(
        _TaskSource(
          TaskCalendarViewData(
            days: {
              date: CalendarTaskDayData(
                timedTasks: [completed],
                rruleHasMore: true,
              ),
            },
          ),
        ),
        _HabitSource(const []),
      );
      provider.setSelectedDate(date);
      await _waitUntilLoaded(provider);

      expect(provider.state.day(date).timedTasks, [completed]);
      expect(provider.state.day(date).taskData.timedTasks, [completed]);
      expect(provider.state.day(date).rruleHasMore, isTrue);

      await provider.updateConfig(showCompletedTasks: false);
      expect(provider.state.day(date).timedTasks, isEmpty);
    });

    test('非零点的重复习惯会投影到对应日期', () async {
      final date = DateTime(2026, 4, 13);
      final habit = Habit(
        name: '早间习惯',
        icon: '',
        remindTime: DateTime(2026, 4, 12, 9),
        startDate: DateTime(2026, 4, 12),
        totalCheckInCount: 0,
        longestContinuousCheckInDays: 0,
        rrule: RepeatPattern.parse('FREQ=DAILY'),
      )..checkInContext = YesNoCheckInContext();
      final provider = CalendarPageProvider();
      provider.updateDependencies(
        _TaskSource(TaskCalendarViewData()),
        _HabitSource([habit]),
      );
      provider.setSelectedDate(date);
      await _waitUntilLoaded(provider);

      expect(provider.state.day(date).timedHabits, [habit]);
      expect(provider.state.day(date).allDayHabits, isEmpty);
    });
  });
}
