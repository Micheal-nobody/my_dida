import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/themes/app_color_palette.dart';
import 'package:my_dida/core/themes/app_theme.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_group.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/services/task_trash_service.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card/task_checkbox.dart';
import 'package:my_dida/features/tasks/widgets/task/task_kanban_view.dart';
import 'package:my_dida/features/tasks/widgets/task/task_list_view.dart';
import 'package:provider/provider.dart';

import '../../../test_support/task_test_harness.dart';

class _FakeChecklistProvider extends ChangeNotifier
    implements ChecklistProvider {
  @override
  ChecklistRef getById(int? checklistId) =>
      ChecklistRef(id: checklistId ?? 41, name: '工作');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late TaskTestHarness harness;

  setUp(() async {
    harness = await TaskTestHarness.create();
    getIt.registerSingleton<AppMessageService>(AppMessageService());
  });

  tearDown(() => harness.dispose());

  Future<TaskPageProvider> createProvider(List<Task> tasks) async {
    await harness.taskRepository.insertAll(tasks);
    final provider = harness.createPageProvider(checklistId: 41);
    addTearDown(provider.dispose);
    final stopwatch = Stopwatch()..start();
    while (provider.currentTasks.length != tasks.length &&
        stopwatch.elapsed < const Duration(seconds: 2)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(provider.currentTasks.length, tasks.length);
    return provider;
  }

  Future<void> pumpView(
    WidgetTester tester,
    TaskPageProvider provider,
    Widget view,
  ) => tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<TaskPageProvider>.value(value: provider),
        ChangeNotifierProvider<ChecklistProvider>.value(
          value: _FakeChecklistProvider(),
        ),
        Provider<TaskCompletionService>.value(value: harness.completionService),
        Provider<TaskTrashService>.value(value: harness.trashService),
      ],
      child: MaterialApp(
        theme: AppTheme.light(AppColorPalette.orange),
        scaffoldMessengerKey: getIt<AppMessageService>().scaffoldMessengerKey,
        home: Scaffold(body: view),
      ),
    ),
  );

  testWidgets('列表长按任务进入多选，点选切换选择并禁用滑动操作', (tester) async {
    final first = Task(name: '第一项', checklistId: 41);
    final second = Task(name: '第二项', checklistId: 41);
    final provider = (await tester.runAsync(
      () => createProvider([first, second]),
    ))!;
    const checklist = ChecklistRef(id: 41, name: '工作');
    await pumpView(
      tester,
      provider,
      TaskListView(
        groups: [
          TaskGroup(
            key: const AllTasksGroupKey(),
            label: '全部',
            tasks: [first, second],
          ),
        ],
        allChecklists: const [checklist],
        currentChecklist: checklist,
        isTodayTasks: false,
        onSwipeRightOnBlank: () {},
      ),
    );

    expect(find.byType(Dismissible), findsNWidgets(2));
    await tester.longPress(find.text('第一项'));
    await tester.pump();

    expect(provider.isSelectionMode, isTrue);
    expect(provider.isSelected(first.id), isTrue);
    expect(find.byType(TaskCheckbox), findsNWidgets(2));
    expect(find.byType(Dismissible), findsNothing);

    await tester.tap(find.text('第二项'));
    await tester.pump();
    expect(provider.selectedTaskCount, 2);
    expect(provider.isSelected(second.id), isTrue);

    await tester.tap(find.text('第一项'));
    await tester.pump();
    expect(provider.selectedTaskCount, 1);
    expect(provider.isSelected(first.id), isFalse);
  });

  testWidgets('看板长按任务进入多选并隐藏拖拽手柄，点选可追加任务', (tester) async {
    final first = Task(name: '看板第一项', checklistId: 41);
    final second = Task(name: '看板第二项', checklistId: 41);
    final provider = (await tester.runAsync(
      () => createProvider([first, second]),
    ))!;
    final group = TaskGroup(
      key: const UngroupedGroupKey(),
      label: '未分组',
      tasks: [first, second],
    );
    const checklist = ChecklistRef(id: 41, name: '工作');
    await pumpView(
      tester,
      provider,
      TaskKanbanView(groups: [group], currentChecklist: checklist),
    );

    expect(
      find.byKey(ValueKey('board_drag_handle_${first.id}')),
      findsOneWidget,
    );
    await tester.longPress(find.text('看板第一项'));
    await tester.pump();

    expect(provider.isSelectionMode, isTrue);
    expect(provider.isSelected(first.id), isTrue);
    expect(find.byType(TaskCheckbox), findsNWidgets(2));
    expect(find.byType(Dismissible), findsNothing);
    expect(find.byIcon(Icons.drag_indicator), findsNothing);

    await tester.tap(find.text('看板第二项'));
    await tester.pump();
    expect(provider.selectedTaskCount, 2);
    expect(provider.isSelected(second.id), isTrue);
  });
}
