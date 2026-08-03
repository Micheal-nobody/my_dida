import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';

import 'test_support/task_test_harness.dart';

Future<void> _waitForTasks(TaskProvider provider, int expectedCount) async {
  final stopwatch = Stopwatch()..start();
  while (provider.currentTasks.length != expectedCount &&
      stopwatch.elapsedMilliseconds < 2000) {
    await Future.delayed(const Duration(milliseconds: 50));
  }
}

Future<void> _waitForTaskCondition(
  TaskProvider provider,
  bool Function(List<Task> tasks) condition,
) async {
  final stopwatch = Stopwatch()..start();
  while (!condition(provider.currentTasks) &&
      stopwatch.elapsedMilliseconds < 2000) {
    await Future.delayed(const Duration(milliseconds: 50));
  }
}

void main() {
  group('TaskProvider', () {
    late TaskTestHarness harness;
    late TaskProvider provider;

    setUp(() async {
      harness = await TaskTestHarness.create();
      provider = harness.createProvider();
    });

    tearDown(() async {
      await harness.dispose();
    });

    test('mutation methods refresh currentTasks', () async {
      await Future.delayed(Duration.zero);

      final task = Task(
        name: 'Original',
        isAllDay: false,
        startTime: DateTime(2026, 4, 12, 9),
      );

      await provider.addTask(task);
      final allTasksInDb = await harness.taskRepository.getAllData();
      print('DEBUG: allTasksInDb: $allTasksInDb');
      await _waitForTasks(provider, 1);
      final created = provider.currentTasks.single;

      await provider.updateTitle(created, 'Updated');
      await _waitForTaskCondition(
        provider,
        (tasks) => tasks.isNotEmpty && tasks.first.name == 'Updated',
      );

      expect(provider.currentTasks.single.name, 'Updated');
    });

    test('日历变更监听不依赖当前清单', () async {
      var changes = 0;
      provider.calendarChanges.addListener(() => changes++);
      await Future<void>.delayed(Duration.zero);
      final initialChanges = changes;

      await harness.taskRepository.addTask(
        Task(name: '其他清单任务', checklistId: 99),
      );
      final stopwatch = Stopwatch()..start();
      while (changes == initialChanges &&
          stopwatch.elapsedMilliseconds < 2000) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      expect(changes, greaterThan(initialChanges));
    });

    test('物理清单固定按未分组和列 sortOrder 分组并嵌套子任务', () async {
      final physicalProvider = harness.createProvider(checklistId: 41);
      final parent = Task(
        name: '父',
        checklistId: 41,
        columnId: 8,
        sortOrder: 20,
      );
      await harness.taskRepository.addTask(parent);
      await harness.taskRepository.addTask(
        Task(name: '子', checklistId: 41, parentTaskId: parent.id, sortOrder: 0),
      );
      await harness.taskRepository.addTask(
        Task(name: '未分组', checklistId: 41, sortOrder: 10),
      );
      await _waitForTasks(physicalProvider, 3);
      final groups = physicalProvider.getPhysicalTaskGroups([
        ChecklistColumn(checklistId: 41, name: '后', sortOrder: 9)..id = 8,
        ChecklistColumn(checklistId: 41, name: '前', sortOrder: 1)..id = 7,
      ]);
      expect(groups.map((group) => group.title), ['已置顶', '未分组', '前', '后']);
      expect(groups.last.tasks.map((task) => task.name), ['父']);
      expect(
        physicalProvider
            .childrenOf(groups.last.tasks.single)
            .map((task) => task.name),
        ['子'],
      );
    });

    test('智能清单无自定义列但允许按属性分组拖动', () async {
      final smartProvider = harness.createProvider(
        checklistId: -4,
        checklistName: '所有',
        viewMode: ChecklistViewMode.kanban,
      );
      expect(smartProvider.getPhysicalTaskGroups(const []), isEmpty);
      expect(smartProvider.canDragCurrentTasks, isTrue);
    });

    test('非默认 ID 收集箱仍使用持久化看板与自定义拖动能力', () async {
      final inboxProvider = harness.createProvider(
        checklistId: 987,
        role: ChecklistRole.inbox,
        viewMode: ChecklistViewMode.kanban,
      );
      expect(inboxProvider.currentChecklist!.isInbox, isTrue);
      expect(
        inboxProvider.currentChecklist!.viewMode,
        ChecklistViewMode.kanban,
      );
      expect(inboxProvider.canDragCurrentTasks, isTrue);
    });

    test('每个清单独立持久化视图与分组偏好', () async {
      final first = harness.createProvider(checklistId: 42);
      await Future<void>.delayed(Duration.zero);
      first
        ..setViewMode(TaskViewMode.board)
        ..setGroupBy(TaskGroupBy.priority)
        ..setSortBy(TaskSortBy.title);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      final restored = harness.createProvider(checklistId: 42);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final viewState = restored.viewState;
      expect(viewState.viewMode, TaskViewMode.board);
      expect(viewState.groupBy, TaskGroupBy.priority);
      expect(viewState.sortBy, TaskSortBy.title);
    });

    test('完成和取消完成保持 columnId 与 sortOrder', () async {
      final task = Task(
        name: '位置稳定',
        checklistId: 1,
        columnId: 88,
        sortOrder: 12345,
      );
      final created = await provider.addTask(task);
      await provider.updateTaskIsDone(created, true);
      var stored = await harness.taskRepository.selectById(created.id);
      expect((stored!.columnId, stored.sortOrder), (88, 12345));
      await provider.updateTaskIsDone(stored, false);
      stored = await harness.taskRepository.selectById(created.id);
      expect((stored!.columnId, stored.sortOrder), (88, 12345));
    });

    test('pure isar watch test', () async {
      final repo = harness.taskRepository;
      final list = <List<Task>>[];
      final sub = repo.watchByChecklistId(1).listen(list.add);

      await Future.delayed(Duration.zero);

      await repo.addTask(Task(name: 'Test Task', isAllDay: false));
      await Future.delayed(const Duration(milliseconds: 100));

      print('DEBUG: Pure watch events count: ${list.length}, events: $list');
      await sub.cancel();
    });

    test(
      'loadCalendarTaskViewData returns grouped tasks and future tasks',
      () async {
        await Future.delayed(Duration.zero);

        await provider.addTask(
          Task(
            name: 'Visible',
            isAllDay: false,
            startTime: DateTime(2026, 4, 12, 9),
          ),
        );
        await provider.addTask(
          Task(
            name: 'Future',
            isAllDay: false,
            startTime: DateTime(2026, 4, 20, 9),
          ),
        );

        final data = await provider.loadCalendarTaskViewData(
          visibleDates: [DateTime(2026, 4, 12)],
          rruleBatchLimit: {DateTime(2026, 4, 12): 5},
        );

        expect(
          data.days[DateTime(2026, 4, 12)]?.allTasks.map((task) => task.name),
          contains('Visible'),
        );
        var allTasks = data.days.values
            .expand((day) => day.allTasks)
            .map((task) => task.name);
        expect(allTasks, contains('Future'));
      },
    );

    test('SidebarConfigProvider manages settings correctly', () async {
      // Register SidebarConfigProvider in harness GetIt since it's not automatically there
      getIt.registerSingleton<SidebarConfigProvider>(SidebarConfigProvider());
      final configProvider = getIt<SidebarConfigProvider>();

      expect(configProvider.config.theme, AppTheme.system);
      expect(configProvider.config.showProfile, true);

      await configProvider.updateTheme(AppTheme.dark);
      await configProvider.updateModuleVisibility(
        showProfile: false,
        showSearch: false,
      );

      expect(configProvider.config.theme, AppTheme.dark);
      expect(configProvider.config.showProfile, false);
      expect(configProvider.config.showSearch, false);
    });

    test('TaskProvider getSmartListCounts and smart list filters', () async {
      await Future.delayed(Duration.zero);

      final now = DateTime.now();
      final tomorrow = now.add(const Duration(days: 1));

      // Add a today task
      await provider.addTask(
        Task(name: 'Today Task', isAllDay: false, startTime: now),
      );

      // Add a tomorrow task
      await provider.addTask(
        Task(name: 'Tomorrow Task', isAllDay: false, startTime: tomorrow),
      );

      final counts = await provider.getSmartListCounts();

      expect(counts[-1], 1); // Today
      expect(counts[-2], 1); // Tomorrow
      expect(counts.containsKey(1), isFalse); // 收集箱是物理清单，不属于智能清单计数
      expect(counts[-4], 2); // All

      // Toggle done on Today Task
      final tasks = await harness.taskRepository.getAllData();
      final todayTask = tasks.firstWhere((t) => t.name == 'Today Task');
      await provider.updateTaskIsDone(todayTask, true);

      final counts2 = await provider.getSmartListCounts();
      expect(counts2[-1], 0); // Today now has 0 incomplete
      expect(counts2[-5], 1); // Completed has 1 task

      // Delete tomorrow task (enters Trash)
      final tomorrowTask = tasks.firstWhere((t) => t.name == 'Tomorrow Task');
      await provider.deleteTask(tomorrowTask);

      final counts3 = await provider.getSmartListCounts();
      expect(counts3[-2], 0); // Tomorrow now has 0
      expect(counts3[-6], 1); // Trash has 1 task (deleted task operation)
    });

    test(
      'TaskProvider getTaskCountsByChecklistIds respects visibleRange preferences',
      () async {
        await Future.delayed(Duration.zero);

        final checklistId = 42;
        final provider42 = harness.createProvider(checklistId: checklistId);

        // 1. Add tasks with various statuses for checklist 42
        final task1 = Task(name: 'Uncompleted Task', checklistId: checklistId);
        final task2 = Task(name: 'Completed Task', checklistId: checklistId);
        await provider42.addTask(task1);
        await provider42.addTask(task2);

        // Make task2 completed
        final tasks = await harness.taskRepository.getAllData();
        final t2 = tasks.firstWhere((t) => t.name == 'Completed Task');
        await provider42.updateTaskIsDone(t2, true);

        // 2. Test default preference: undone (only uncompleted)
        final counts1 = await provider.getTaskCountsByChecklistIds([
          checklistId,
        ]);
        expect(
          counts1[checklistId],
          1,
        ); // Only 'Uncompleted Task' should be counted

        // 3. Set preference to all and check count
        provider42.setVisibleRange(TaskVisibleRange.all);
        await Future.delayed(const Duration(milliseconds: 50));
        final counts2 = await provider.getTaskCountsByChecklistIds([
          checklistId,
        ]);
        expect(counts2[checklistId], 2); // Both tasks

        // 4. Set preference to done and check count
        provider42.setVisibleRange(TaskVisibleRange.done);
        await Future.delayed(const Duration(milliseconds: 50));
        final counts3 = await provider.getTaskCountsByChecklistIds([
          checklistId,
        ]);
        expect(counts3[checklistId], 1); // Only completed task
      },
    );

    test('getGlobalTags retrieves and caches all unique tags', () async {
      await Future.delayed(Duration.zero);

      // Create some tasks with tags
      final task1 = Task(
        name: 'Task 1',
        isAllDay: false,
        tags: ['Work', 'Coding'],
      );
      final task2 = Task(
        name: 'Task 2',
        isAllDay: false,
        tags: ['Life', 'Coding'],
      );
      await provider.addTask(task1);
      await provider.addTask(task2);

      // Fetch global tags - should be sorted alphabetically
      final tags = await provider.getGlobalTags();
      expect(tags, ['Coding', 'Life', 'Work']);

      // updateTags should incrementally update cache
      final tasks = await harness.taskRepository.getAllData();
      final t1 = tasks.firstWhere((t) => t.name == 'Task 1');
      await provider.updateTags(t1, ['Work', 'Coding', 'Urgent']);

      final tags2 = await provider.getGlobalTags();
      expect(tags2, ['Coding', 'Life', 'Urgent', 'Work']);

      // deleteTask should clear the cache and trigger a reload
      final t2 = tasks.firstWhere((t) => t.name == 'Task 2');
      await provider.deleteTask(t2);

      final tags3 = await provider.getGlobalTags();
      expect(tags3, [
        'Coding',
        'Urgent',
        'Work',
      ]); // Life is gone since Task 2 is deleted
    });
  });
}
