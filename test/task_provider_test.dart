import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_view_preference.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';

import 'test_support/task_test_harness.dart';

Future<void> _waitUntil(bool Function() condition) async {
  final stopwatch = Stopwatch()..start();
  while (!condition() && stopwatch.elapsed < const Duration(seconds: 2)) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  expect(condition(), isTrue, reason: '等待 TaskProvider 应用级状态更新超时');
}

void main() {
  group('TaskProvider 应用级能力', () {
    late TaskTestHarness harness;
    late TaskProvider provider;

    setUp(() async {
      harness = await TaskTestHarness.create();
      provider = harness.createProvider();
    });

    tearDown(() async {
      provider.dispose();
      await harness.dispose();
    });

    test('监听全部任务并发布日历变更', () async {
      var calendarChanges = 0;
      provider.calendarChanges.addListener(() => calendarChanges++);
      final task = Task(name: '任意清单任务', checklistId: 99);
      await harness.taskRepository.addTask(task);

      await _waitUntil(() => provider.tasks.any((item) => item.id == task.id));
      expect(calendarChanges, greaterThan(0));
    });

    test('聚合全局标签', () async {
      await harness.taskRepository.addTask(
        Task(name: '任务一', tags: ['工作', '开发']),
      );
      await harness.taskRepository.addTask(
        Task(name: '任务二', tags: ['生活', '开发']),
      );

      await _waitUntil(() => provider.globalTags.length == 3);
      expect(provider.globalTags.toSet(), {'工作', '开发', '生活'});
    });

    test('提供智能清单与物理清单计数', () async {
      final now = DateTime.now();
      await harness.taskRepository.addTask(
        Task(
          name: '今天',
          checklistId: 42,
          initialTime: TaskTime.fromWallClock(startTime: now),
        ),
      );
      final completed = Task(name: '已完成', checklistId: 42, isDone: true);
      await harness.taskRepository.addTask(completed);
      await harness.viewPreferenceRepository.save(
        ChecklistViewPreference(
          checklistId: 42,
          viewMode: ChecklistViewMode.list,
          groupMode: ChecklistGroupMode.none,
          sortMode: ChecklistSortMode.custom,
          visibleRange: TaskVisibleRange.all,
        ),
      );

      final smartCounts = await provider.getSmartListCounts();
      final physicalCounts = await provider.getTaskCountsByChecklistIds([42]);
      expect(smartCounts[-4], 1);
      expect(smartCounts[-5], 1);
      expect(physicalCounts[42], 2);
    });

    test('未保存视图偏好的普通清单默认计数未完成任务', () async {
      await harness.taskRepository.addTask(
        Task(name: '未完成任务', checklistId: 42),
      );
      await harness.taskRepository.addTask(
        Task(name: '已完成任务', checklistId: 42, isDone: true),
      );

      final counts = await provider.getTaskCountsByChecklistIds([42]);

      expect(counts[42], 1);
    });

    test('按公开查询接口搜索任务', () async {
      await harness.taskRepository.addTask(Task(name: '项目复盘'));
      await harness.taskRepository.addTask(Task(name: '购买牛奶'));

      final results = await provider.searchTasks(
        query: '复盘',
        statusFilter: TaskVisibleRange.undone,
        searchInText: true,
        searchInSubtasks: false,
        searchInNotes: false,
      );
      expect(results.map((task) => task.name), ['项目复盘']);
    });

    test('生成日历页面投影', () async {
      final visibleDate = DateTime(2026, 4, 12);
      await harness.taskRepository.addTask(
        Task(
          name: '日历任务',
          initialTime: TaskTime.fromWallClock(
            startTime: DateTime(2026, 4, 12, 9),
          ),
        ),
      );

      final data = await provider.loadCalendarTaskViewData(
        visibleDates: [visibleDate],
        rruleBatchLimit: {visibleDate: 5},
      );
      expect(
        data.days[visibleDate]?.allTasks.map((task) => task.name),
        contains('日历任务'),
      );
    });
  });
}
