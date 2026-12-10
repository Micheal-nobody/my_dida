import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_group.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/services/smart_list_membership.dart';

import 'test_support/task_test_harness.dart';

Future<void> _waitUntil(bool Function() condition) async {
  final stopwatch = Stopwatch()..start();
  while (!condition() && stopwatch.elapsed < const Duration(seconds: 2)) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  expect(condition(), isTrue, reason: '等待 TaskPageProvider 状态更新超时');
}

Future<void> _waitUntilAsync(Future<bool> Function() condition) async {
  final stopwatch = Stopwatch()..start();
  var result = await condition();
  while (!result && stopwatch.elapsed < const Duration(seconds: 2)) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    result = await condition();
  }
  expect(result, isTrue, reason: '等待异步状态更新超时');
}

void main() {
  group('TaskPageProvider', () {
    late TaskTestHarness harness;

    setUp(() async {
      harness = await TaskTestHarness.create();
    });

    tearDown(() async {
      await harness.dispose();
    });

    test('创建后立即订阅当前物理清单，切换清单后停止接收旧清单数据', () async {
      final provider = harness.createPageProvider(checklistId: 41);
      addTearDown(provider.dispose);

      await harness.taskRepository.addTask(
        Task(name: '清单 41', checklistId: 41),
      );
      await _waitUntil(
        () => provider.currentTasks.singleOrNull?.name == '清单 41',
      );

      await provider.updateChecklistState(
        const ChecklistRef(id: 42, name: '清单 42'),
        const [
          ChecklistRef(id: 41, name: '清单 41'),
          ChecklistRef(id: 42, name: '清单 42'),
        ],
      );
      await harness.taskRepository.addTask(
        Task(name: '清单 42', checklistId: 42),
      );
      await _waitUntil(
        () => provider.currentTasks.singleOrNull?.name == '清单 42',
      );

      await harness.taskRepository.addTask(
        Task(name: '旧清单新增', checklistId: 41),
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(provider.currentTasks.map((task) => task.name), ['清单 42']);
      expect(provider.currentChecklist.id, 42);
      expect(provider.allChecklists.map((item) => item.id), [41, 42]);
    });

    test('智能清单分别订阅今天、明天、最近七天、所有、已完成和垃圾箱', () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 9);
      final tomorrow = today.add(const Duration(days: 1));
      final later = today.add(const Duration(days: 3));
      final provider = harness.createPageProvider(checklistId: -1);
      addTearDown(provider.dispose);

      await harness.taskRepository.addTask(
        Task(
          name: '今天',
          initialTime: TaskTime(startTime: today),
        ),
      );
      await harness.taskRepository.addTask(
        Task(
          name: '明天',
          initialTime: TaskTime(startTime: tomorrow),
        ),
      );
      await harness.taskRepository.addTask(
        Task(
          name: '稍后',
          initialTime: TaskTime(startTime: later),
        ),
      );
      final completed = Task(name: '已完成');
      await harness.taskRepository.addTask(completed);
      completed
        ..isDone = true
        ..completedAt = now;
      await harness.taskRepository.update(completed);
      final deleted = Task(name: '垃圾箱');
      await harness.taskRepository.addTask(deleted);
      deleted.deletedAt = now;
      await harness.taskRepository.update(deleted);

      final cases = <ChecklistRef, Set<String>>{
        AppConstants.todayCheckList: {'今天'},
        AppConstants.tomorrowCheckList: {'明天'},
        AppConstants.nextSevenDaysCheckList: {'今天', '明天', '稍后'},
        AppConstants.allCheckList: {'今天', '明天', '稍后'},
        AppConstants.completedCheckList: {'已完成'},
        AppConstants.trashCheckList: {'垃圾箱'},
      };
      for (final entry in cases.entries) {
        await provider.updateChecklistState(entry.key, cases.keys.toList());
        await _waitUntil(
          () => provider.currentTasks
              .map((task) => task.name)
              .toSet()
              .containsAll(entry.value),
        );
        expect(
          provider.currentTasks.map((task) => task.name).toSet(),
          entry.value,
        );
      }

      await provider.updateChecklistState(
        AppConstants.completedCheckList,
        cases.keys.toList(),
      );
      await _waitUntil(() => provider.currentTasks.length == 1);
      expect(
        provider
            .getGroupedCurrentTasks()
            .expand((group) => group.tasks)
            .map((task) => task.name),
        contains('已完成'),
      );
    });

    test('未显式指定时区的晚间任务仍归属当天智能清单', () async {
      final now = DateTime.now();
      final lateToday = DateTime(now.year, now.month, now.day, 20);
      final provider = harness.createPageProvider(checklistId: -1);
      addTearDown(provider.dispose);

      await harness.taskRepository.addTask(
        Task(
          name: '今天晚间',
          initialTime: TaskTime(startTime: lateToday),
        ),
      );

      await _waitUntil(
        () => provider.currentTasks.any((task) => task.name == '今天晚间'),
      );
      expect(
        await harness.taskRepository.getTodayTasksCount(),
        1,
        reason: '抽屉“今天”计数应包含当天晚间任务',
      );
      expect(
        await harness.taskRepository.getTomorrowTasksCount(),
        0,
        reason: '抽屉“明天”计数不应包含当天晚间任务',
      );
    });

    test('今天智能清单包含已过期任务，明天与最近七天排除已过期任务', () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 9);
      final yesterday = today.subtract(const Duration(days: 1));
      final tomorrow = today.add(const Duration(days: 1));
      final provider = harness.createPageProvider(checklistId: -1);
      addTearDown(provider.dispose);

      await harness.taskRepository.addTask(
        Task(
          name: '今天任务',
          initialTime: TaskTime(startTime: today),
        ),
      );
      await harness.taskRepository.addTask(
        Task(
          name: '过期任务',
          initialTime: TaskTime(startTime: yesterday),
        ),
      );
      await harness.taskRepository.addTask(
        Task(
          name: '跨天过期任务',
          initialTime: TaskTime(
            startTime: yesterday,
            endTime: tomorrow.add(const Duration(hours: 9)),
          ),
        ),
      );
      await harness.taskRepository.addTask(
        Task(
          name: '明天任务',
          initialTime: TaskTime(startTime: tomorrow),
        ),
      );

      await _waitUntil(() => provider.currentTasks.length == 3);
      expect(provider.currentTasks.map((task) => task.name).toSet(), {
        '今天任务',
        '过期任务',
        '跨天过期任务',
      });
      expect(
        await harness.taskRepository.getTodayTasksCount(),
        3,
        reason: '今天的计数应包含已过期任务',
      );

      await provider.updateChecklistState(
        AppConstants.tomorrowCheckList,
        const [AppConstants.todayCheckList, AppConstants.tomorrowCheckList],
      );
      await _waitUntil(
        () => provider.currentTasks
            .map((task) => task.name)
            .toSet()
            .contains('明天任务'),
      );
      expect(
        provider.currentTasks.map((task) => task.name).toSet(),
        {'明天任务'},
        reason: '明天不应展示已过期任务',
      );
      expect(await harness.taskRepository.getTomorrowTasksCount(), 1);

      await provider.updateChecklistState(
        AppConstants.nextSevenDaysCheckList,
        const [
          AppConstants.todayCheckList,
          AppConstants.nextSevenDaysCheckList,
        ],
      );
      await _waitUntil(() => provider.currentTasks.length == 2);
      expect(
        provider.currentTasks.map((task) => task.name).toSet(),
        {'今天任务', '明天任务'},
        reason: '最近七天不应展示已过期任务',
      );
      expect(await harness.taskRepository.getNext7DaysTasksCount(), 2);
    });

    test('视图设置按清单持久化，并且相同值不会重复通知', () async {
      final provider = harness.createPageProvider(checklistId: 41);
      addTearDown(provider.dispose);
      var notifications = 0;
      provider.addListener(() => notifications++);

      provider.setViewMode(ChecklistViewMode.kanban);
      provider.setGroupBy(ChecklistGroupMode.priority);
      provider.setSortBy(ChecklistSortMode.title);
      provider.setVisibleRange(TaskVisibleRange.done);
      final changedNotifications = notifications;
      provider
        ..setViewMode(ChecklistViewMode.kanban)
        ..setGroupBy(ChecklistGroupMode.priority)
        ..setSortBy(ChecklistSortMode.title)
        ..setVisibleRange(TaskVisibleRange.done);
      expect(notifications, changedNotifications);

      await _waitUntilAsync(
        () async =>
            (await harness.viewPreferenceRepository.findByChecklistId(
              41,
            ))?.visibleRange ==
            TaskVisibleRange.done,
      );
      final restored = harness.createPageProvider(checklistId: 41);
      addTearDown(restored.dispose);
      await _waitUntil(
        () => restored.viewState.groupBy == ChecklistGroupMode.priority,
      );
      expect(restored.viewState.viewMode, ChecklistViewMode.kanban);
      expect(restored.viewState.sortBy, ChecklistSortMode.title);
      expect(restored.viewState.visibleRange, TaskVisibleRange.done);
    });

    test('按页面视图设置过滤、排序和分组当前任务', () async {
      final provider = harness.createPageProvider(
        checklistId: 41,
        allChecklists: const [ChecklistRef(id: 41, name: '工作')],
      );
      addTearDown(provider.dispose);
      await harness.taskRepository.addTask(
        Task(name: '低优先级', checklistId: 41, priority: TaskPriority.low),
      );
      await harness.taskRepository.addTask(
        Task(name: '高优先级', checklistId: 41, priority: TaskPriority.high),
      );
      final done = Task(
        name: '已完成',
        checklistId: 41,
        priority: TaskPriority.high,
      );
      await harness.taskRepository.addTask(done);
      done.isDone = true;
      await harness.taskRepository.update(done);
      await _waitUntil(
        () =>
            provider.currentTasks.length == 3 &&
            provider.currentTasks
                .where((task) => task.name == '已完成')
                .single
                .isDone,
      );

      provider
        ..setVisibleRange(TaskVisibleRange.undone)
        ..setGroupBy(ChecklistGroupMode.priority)
        ..setSortBy(ChecklistSortMode.priority);
      final groups = provider.getGroupedCurrentTasks();

      expect(
        groups
            .firstWhere(
              (group) => group.key == const PriorityGroupKey(TaskPriority.high),
            )
            .tasks
            .map((task) => task.name),
        ['高优先级'],
      );
      expect(
        groups
            .firstWhere(
              (group) => group.key == const PriorityGroupKey(TaskPriority.low),
            )
            .tasks
            .map((task) => task.name),
        ['低优先级'],
      );
      expect(
        groups.expand((group) => group.tasks).map((task) => task.name),
        isNot(contains('已完成')),
      );
      await _waitUntilAsync(
        () async =>
            (await harness.viewPreferenceRepository.findByChecklistId(
              41,
            ))?.sortMode ==
            ChecklistSortMode.priority,
      );
    });

    test('物理清单分组保留置顶、未分组、列顺序和子任务层级', () async {
      final provider = harness.createPageProvider(checklistId: 41);
      addTearDown(provider.dispose);
      final parent = Task(
        name: '父任务',
        checklistId: 41,
        columnId: 8,
        sortOrder: 20,
      );
      await harness.taskRepository.addTask(parent);
      await harness.taskRepository.addTask(
        Task(name: '子任务', checklistId: 41, parentTaskId: parent.id),
      );
      await harness.taskRepository.addTask(
        Task(name: '未分组', checklistId: 41, sortOrder: 10),
      );
      await _waitUntil(() => provider.currentTasks.length == 3);

      final groups = provider.getPhysicalTaskGroups([
        ChecklistColumn(checklistId: 41, name: '后', sortOrder: 9)..id = 8,
        ChecklistColumn(checklistId: 41, name: '前', sortOrder: 1)..id = 7,
      ]);
      expect(groups.map((group) => group.label), ['已置顶', '未分组', '前', '后']);
      expect(groups.last.tasks.map((task) => task.name), ['父任务']);
      expect(provider.childrenOf(parent).map((task) => task.name), ['子任务']);
    });

    test('任务可移动到置顶、优先级、标签、清单和自定义列分组', () async {
      final provider = harness.createPageProvider(
        checklistId: 41,
        allChecklists: const [
          ChecklistRef(id: 41, name: '来源'),
          ChecklistRef(id: 42, name: '目标'),
        ],
      );
      addTearDown(provider.dispose);
      final sourceChecklist = Checklist(name: '来源')..id = 41;
      final targetChecklist = Checklist(name: '目标')..id = 42;
      await harness.checklistRepository.insertAll([
        sourceChecklist,
        targetChecklist,
      ]);
      final targetColumn = ChecklistColumn(
        checklistId: 41,
        name: '目标列',
        sortOrder: 0,
      )..id = 9;
      await harness.isar.writeTxn(
        () => harness.isar.checklistColumns.put(targetColumn),
      );
      final task = Task(name: '待移动', checklistId: 41, tags: ['旧标签']);
      await harness.taskRepository.addTask(task);

      await provider.moveTaskToGroup(task, key: const PinnedGroupKey());
      expect(
        (await harness.taskRepository.selectById(task.id))!.isPinned,
        isTrue,
      );

      provider.setGroupBy(ChecklistGroupMode.priority);
      await provider.moveTaskToGroup(
        task,
        key: const PriorityGroupKey(TaskPriority.high),
      );
      expect(
        (await harness.taskRepository.selectById(task.id))!.priority,
        TaskPriority.high,
      );

      provider.setGroupBy(ChecklistGroupMode.tag);
      await provider.moveTaskToGroup(task, key: const TagGroupKey('新标签'));
      expect((await harness.taskRepository.selectById(task.id))!.tags, [
        '新标签',
        '旧标签',
      ]);

      provider.setGroupBy(ChecklistGroupMode.checklist);
      await provider.moveTaskToGroup(task, key: const ChecklistGroupKey(42));
      expect(
        (await harness.taskRepository.selectById(task.id))!.checklistId,
        42,
      );

      provider.setGroupBy(ChecklistGroupMode.none);
      await provider.updateChecklistState(
        const ChecklistRef(id: 41, name: '来源'),
        provider.allChecklists,
      );
      await provider.moveTaskToGroup(
        task,
        key: const ColumnGroupKey(9),
        targetIndex: 2,
      );
      final moved = (await harness.taskRepository.selectById(task.id))!;
      expect((moved.checklistId, moved.columnId), (41, 9));
    });

    test('任务可移动到日期分组或清除排期', () async {
      final provider = harness.createPageProvider(checklistId: 41);
      addTearDown(provider.dispose);
      final task = Task(
        name: '日期移动',
        checklistId: 41,
        initialTime: TaskTime(startTime: DateTime(2026, 1, 1)),
      );
      await harness.taskRepository.addTask(task);
      provider.setGroupBy(ChecklistGroupMode.date);

      await provider.moveTaskToGroup(
        task,
        key: const DateGroupKey(TaskDateBucket.tomorrow),
      );
      var stored = (await harness.taskRepository.selectById(task.id))!;
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      expect(stored.startTime, isNotNull);
      expect(stored.endTime, isNull);
      expect(
        (
          stored.startTime!.year,
          stored.startTime!.month,
          stored.startTime!.day,
        ),
        (tomorrow.year, tomorrow.month, tomorrow.day),
      );

      await provider.moveTaskToGroup(
        stored,
        key: const DateGroupKey(TaskDateBucket.none),
      );
      stored = (await harness.taskRepository.selectById(task.id))!;
      expect(stored.scheduleAnchor, isNull);
    });

    test('长按选择后可追加、切换和清空选择，导出顺序由页面顺序决定', () async {
      final provider = harness.createPageProvider(checklistId: 41);
      addTearDown(provider.dispose);
      final first = Task(name: '第一项', checklistId: 41);
      final second = Task(name: '第二项', checklistId: 41);
      await harness.taskRepository.insertAll([first, second]);
      await _waitUntil(() => provider.currentTasks.length == 2);

      provider.startSelection(first.id);
      expect(provider.isSelectionMode, isTrue);
      expect(provider.isSelected(first.id), isTrue);
      expect(provider.selectedTaskCount, 1);

      provider.toggleSelection(second.id);
      expect(provider.selectedTaskCount, 2);
      expect(
        provider.selectedTasksIn([second, first]).map((task) => task.name),
        ['第二项', '第一项'],
      );

      provider.toggleSelection(first.id);
      expect(provider.isSelected(first.id), isFalse);
      expect(provider.selectedTaskCount, 1);
      provider.clearSelection();
      expect(provider.isSelectionMode, isFalse);
      expect(provider.selectedTaskCount, 0);
    });

    test('任务离开当前清单时修剪选择，切换清单时清空选择', () async {
      final provider = harness.createPageProvider(checklistId: 41);
      addTearDown(provider.dispose);
      final first = Task(name: '保留', checklistId: 41);
      final second = Task(name: '移出', checklistId: 41);
      await harness.taskRepository.insertAll([first, second]);
      await _waitUntil(() => provider.currentTasks.length == 2);
      provider
        ..startSelection(first.id)
        ..toggleSelection(second.id);

      second.checklistId = 42;
      await harness.taskRepository.update(second);
      await _waitUntil(() => provider.selectedTaskCount == 1);
      expect(provider.isSelected(first.id), isTrue);
      expect(provider.isSelected(second.id), isFalse);

      await provider.updateChecklistState(
        const ChecklistRef(id: 42, name: '目标'),
        const [
          ChecklistRef(id: 41, name: '来源'),
          ChecklistRef(id: 42, name: '目标'),
        ],
      );
      expect(provider.isSelectionMode, isFalse);
      expect(provider.selectedTaskCount, 0);
    });

    test('普通清单删除进入垃圾箱，垃圾箱中删除会永久移除', () async {
      final provider = harness.createPageProvider(checklistId: 41);
      addTearDown(provider.dispose);
      final task = Task(name: '待删除', checklistId: 41);
      await harness.taskRepository.addTask(task);

      await provider.deleteTask(task);
      var stored = await harness.taskRepository.selectById(task.id);
      expect(stored?.deletedAt, isNotNull);

      await provider.updateChecklistState(AppConstants.trashCheckList, const [
        AppConstants.trashCheckList,
      ]);
      await provider.deleteTask(stored!);
      stored = await harness.taskRepository.selectById(task.id);
      expect(stored, isNull);
    });
  });
}
