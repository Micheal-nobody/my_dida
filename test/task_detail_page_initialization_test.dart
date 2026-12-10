import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/checklist/repositories/checklist_view_preference_repository.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/attachment_service.dart';
import 'package:my_dida/features/tasks/services/task_classification_service.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/services/task_content_service.dart';
import 'package:my_dida/features/tasks/services/task_creation_service.dart';
import 'package:my_dida/features/tasks/services/task_organization_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_service.dart';
import 'package:my_dida/features/tasks/widgets/selectors/date_time_selector.dart';
import 'package:my_dida/features/tasks/widgets/selectors/task_priority_selector.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card/task_checkbox.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/task_description_editor.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/sub_task_section.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/task_detail_bottom_bar.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/task_detail_header.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('任务详情页异步加载任务时遵守同步 initState 生命周期', (tester) async {
    final repository = _DelayedTaskRepository();
    final taskProvider = TaskProvider(
      taskRepository: repository,
      viewPreferenceRepository: _UnusedTaskViewPreferenceRepository(),
      taskCalendarProjectionService: _UnusedTaskCalendarProjectionService(),
    );
    addTearDown(() async {
      taskProvider.dispose();
      await repository.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: taskProvider),
          Provider<TaskContentService>.value(
            value: _UnusedTaskContentService(),
          ),
          Provider<TaskClassificationService>.value(
            value: _UnusedTaskClassificationService(),
          ),
        ],
        child: const MaterialApp(home: TaskDetailPage(taskId: 1)),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    repository.completeTask(null);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('任务不存在或已删除'), findsOneWidget);
  });

  testWidgets('任务变更后详情页无需重新进入即刷新', (tester) async {
    await getIt.reset();
    getIt.registerSingleton<AttachmentService>(_UnusedAttachmentService());
    final repository = _DelayedTaskRepository();
    final taskProvider = TaskProvider(
      taskRepository: repository,
      viewPreferenceRepository: _UnusedTaskViewPreferenceRepository(),
      taskCalendarProjectionService: _UnusedTaskCalendarProjectionService(),
    );
    final checklistProvider = _FakeChecklistProvider();
    final taskPageProvider = _FakeTaskPageProvider();
    addTearDown(() async {
      taskProvider.dispose();
      checklistProvider.dispose();
      taskPageProvider.dispose();
      await repository.dispose();
      await getIt.reset();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
          ChangeNotifierProvider<ChecklistProvider>.value(
            value: checklistProvider,
          ),
          ChangeNotifierProvider<TaskPageProvider>.value(
            value: taskPageProvider,
          ),
          Provider<TaskContentService>.value(
            value: _UnusedTaskContentService(),
          ),
          Provider<TaskClassificationService>.value(
            value: _UnusedTaskClassificationService(),
          ),
          Provider<TaskCompletionService>.value(
            value: _UnusedTaskCompletionService(),
          ),
          Provider<TaskCreationService>.value(
            value: _UnusedTaskCreationService(),
          ),
          Provider<TaskOrganizationService>.value(
            value: _UnusedTaskOrganizationService(),
          ),
          Provider<TaskScheduleService>.value(
            value: _UnusedTaskScheduleService(),
          ),
        ],
        child: const MaterialApp(home: TaskDetailPage(taskId: 1)),
      ),
    );

    repository.completeTask(Task(name: '任务', tags: ['旧标签'])..id = 1);
    await tester.pump();
    expect(find.text('旧标签'), findsOneWidget);

    repository.emitTasks([
      Task(name: '任务', tags: ['新标签'])..id = 1,
    ]);
    await tester.pump();

    expect(taskProvider.tasks.single.tags, ['新标签']);
    expect(find.text('旧标签'), findsNothing);
    expect(find.text('新标签'), findsOneWidget);
  });

  testWidgets('任务详情顶部固定展示标题与属性，正文按非空内容分区', (tester) async {
    await getIt.reset();
    getIt.registerSingleton<AttachmentService>(_UnusedAttachmentService());
    final repository = _DelayedTaskRepository();
    final taskProvider = TaskProvider(
      taskRepository: repository,
      viewPreferenceRepository: _UnusedTaskViewPreferenceRepository(),
      taskCalendarProjectionService: _UnusedTaskCalendarProjectionService(),
    );
    final contentService = _RecordingTaskContentService();
    final scheduleService = _RecordingTaskScheduleService();
    final checklistProvider = _FakeChecklistProvider();
    final taskPageProvider = _FakeTaskPageProvider();
    repository.subTasks = [
      Task(name: '已完成子任务', isDone: true)..id = 2,
      Task(name: '未完成子任务一')..id = 3,
      Task(name: '未完成子任务二')..id = 4,
    ];
    addTearDown(() async {
      taskProvider.dispose();
      checklistProvider.dispose();
      taskPageProvider.dispose();
      await repository.dispose();
      await getIt.reset();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
          ChangeNotifierProvider<ChecklistProvider>.value(
            value: checklistProvider,
          ),
          ChangeNotifierProvider<TaskPageProvider>.value(
            value: taskPageProvider,
          ),
          Provider<TaskContentService>.value(value: contentService),
          Provider<TaskClassificationService>.value(
            value: _UnusedTaskClassificationService(),
          ),
          Provider<TaskCompletionService>.value(
            value: _UnusedTaskCompletionService(),
          ),
          Provider<TaskCreationService>.value(
            value: _UnusedTaskCreationService(),
          ),
          Provider<TaskOrganizationService>.value(
            value: _UnusedTaskOrganizationService(),
          ),
          Provider<TaskScheduleService>.value(value: scheduleService),
        ],
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.teal,
              brightness: Brightness.dark,
            ),
          ),
          home: const TaskDetailPage(taskId: 1),
        ),
      ),
    );

    repository.completeTask(
      Task(
        name: '分区任务',
        description: '任务描述',
        rrule: const RepeatPattern.daily(),
        tags: ['工作'],
        checkpoints: [
          CheckPoint(name: '完成步骤', isDone: true),
          CheckPoint(name: '待办步骤'),
        ],
      )..id = 1,
    );
    await tester.pumpAndSettle();

    final title = find.byKey(const ValueKey('title_1'));
    expect(title, findsOneWidget);
    expect(
      find.ancestor(of: title, matching: find.byType(SingleChildScrollView)),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(TaskDetailHeader),
        matching: find.byType(TaskCheckbox),
      ),
      findsOneWidget,
    );
    expect(find.byType(DateTimeSelector), findsOneWidget);
    expect(find.byType(TaskPrioritySelector), findsOneWidget);
    expect(find.text('任务描述'), findsOneWidget);
    expect(find.text('描述'), findsNothing);
    expect(find.text('每天'), findsOneWidget);
    expect(find.text('完成步骤'), findsOneWidget);
    expect(find.text('待办步骤'), findsOneWidget);
    expect(find.text('工作'), findsOneWidget);
    expect(find.text('已完成子任务'), findsOneWidget);
    expect(find.text('未完成子任务一'), findsOneWidget);
    expect(find.text('未完成子任务二'), findsOneWidget);

    await tester.tap(find.byTooltip('更多功能'));
    await tester.pumpAndSettle();
    expect(find.text('跳过本次'), findsOneWidget);
    await tester.tap(find.text('跳过本次'));
    await tester.pump();
    expect(scheduleService.skippedTaskId, 1);
    expect(scheduleService.expectedRevision, 0);
    expect(tester.takeException(), isNull);

    final pageScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    final pageColorScheme = Theme.of(
      tester.element(find.byType(TaskDetailPage)),
    ).colorScheme;
    expect(
      pageScaffold.backgroundColor,
      pageColorScheme.surfaceContainerLowest,
    );
    expect(
      find.descendant(
        of: find.byType(TaskDetailHeader),
        matching: find.byWidgetPredicate((widget) {
          final decoration = widget is Container ? widget.decoration : null;
          return decoration is BoxDecoration && decoration.color != null;
        }),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(SubTaskSection),
        matching: find.byWidgetPredicate((widget) {
          final decoration = widget is Container ? widget.decoration : null;
          return decoration is BoxDecoration && decoration.color != null;
        }),
      ),
      findsOneWidget,
    );

    final titleField = find.descendant(
      of: title,
      matching: find.byType(TextField),
    );
    await tester.enterText(titleField, '新标题');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(contentService.renamedTitle, '新标题');

    final bottomBarContainer = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(TaskDetailBottomBar),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container && widget.decoration is BoxDecoration,
            ),
          )
          .first,
    );
    final decoration = bottomBarContainer.decoration! as BoxDecoration;
    expect(
      decoration.color,
      Theme.of(
        tester.element(find.byType(TaskDetailBottomBar)),
      ).colorScheme.surfaceContainerLowest,
    );
  });

  testWidgets('空内容仅保留紧凑的描述添加入口', (tester) async {
    await getIt.reset();
    getIt.registerSingleton<AttachmentService>(_UnusedAttachmentService());
    final repository = _DelayedTaskRepository();
    final taskProvider = TaskProvider(
      taskRepository: repository,
      viewPreferenceRepository: _UnusedTaskViewPreferenceRepository(),
      taskCalendarProjectionService: _UnusedTaskCalendarProjectionService(),
    );
    final checklistProvider = _FakeChecklistProvider();
    final taskPageProvider = _FakeTaskPageProvider();
    addTearDown(() async {
      taskProvider.dispose();
      checklistProvider.dispose();
      taskPageProvider.dispose();
      await repository.dispose();
      await getIt.reset();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
          ChangeNotifierProvider<ChecklistProvider>.value(
            value: checklistProvider,
          ),
          ChangeNotifierProvider<TaskPageProvider>.value(
            value: taskPageProvider,
          ),
          Provider<TaskContentService>.value(
            value: _UnusedTaskContentService(),
          ),
          Provider<TaskClassificationService>.value(
            value: _UnusedTaskClassificationService(),
          ),
          Provider<TaskCompletionService>.value(
            value: _UnusedTaskCompletionService(),
          ),
          Provider<TaskCreationService>.value(
            value: _UnusedTaskCreationService(),
          ),
          Provider<TaskOrganizationService>.value(
            value: _UnusedTaskOrganizationService(),
          ),
          Provider<TaskScheduleService>.value(
            value: _UnusedTaskScheduleService(),
          ),
        ],
        child: const MaterialApp(home: TaskDetailPage(taskId: 1)),
      ),
    );

    repository.completeTask(Task(name: '空任务')..id = 1);
    await tester.pumpAndSettle();

    expect(find.text('添加备注...'), findsNothing);
    expect(find.text('检查项'), findsNothing);
    expect(find.text('标签'), findsNothing);
    expect(find.text('子任务'), findsNothing);

    await tester.tap(find.byType(TaskDescriptionEditor));
    await tester.pump();
    expect(find.byType(TextField), findsAtLeastNWidgets(2));
  });

  testWidgets('检查点输入 Enter 时先保存当前内容再新建检查点', (tester) async {
    await getIt.reset();
    getIt.registerSingleton<AttachmentService>(_UnusedAttachmentService());
    final repository = _DelayedTaskRepository();
    final taskProvider = TaskProvider(
      taskRepository: repository,
      viewPreferenceRepository: _UnusedTaskViewPreferenceRepository(),
      taskCalendarProjectionService: _UnusedTaskCalendarProjectionService(),
    );
    final contentService = _RecordingTaskContentService();
    final checklistProvider = _FakeChecklistProvider();
    final taskPageProvider = _FakeTaskPageProvider();
    addTearDown(() async {
      taskProvider.dispose();
      checklistProvider.dispose();
      taskPageProvider.dispose();
      await repository.dispose();
      await getIt.reset();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
          ChangeNotifierProvider<ChecklistProvider>.value(
            value: checklistProvider,
          ),
          ChangeNotifierProvider<TaskPageProvider>.value(
            value: taskPageProvider,
          ),
          Provider<TaskContentService>.value(value: contentService),
          Provider<TaskClassificationService>.value(
            value: _UnusedTaskClassificationService(),
          ),
          Provider<TaskCompletionService>.value(
            value: _UnusedTaskCompletionService(),
          ),
          Provider<TaskCreationService>.value(
            value: _UnusedTaskCreationService(),
          ),
          Provider<TaskOrganizationService>.value(
            value: _UnusedTaskOrganizationService(),
          ),
          Provider<TaskScheduleService>.value(
            value: _UnusedTaskScheduleService(),
          ),
        ],
        child: const MaterialApp(home: TaskDetailPage(taskId: 1)),
      ),
    );

    repository.completeTask(
      Task(
        name: '任务',
        checkpoints: [CheckPoint(name: '旧内容')],
      )..id = 1,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('旧内容'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, '新内容');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(contentService.submittedCheckpoints, hasLength(1));
    expect(contentService.submittedCheckpoints.single.index, 0);
    expect(contentService.submittedCheckpoints.single.value.name, '新内容');
  });
}

class _DelayedTaskRepository extends TaskRepository {
  final _taskResult = Completer<Task?>();
  final _tagController = StreamController<List<List<String>>>.broadcast();
  final _taskController = StreamController<List<Task>>.broadcast();
  List<Task> subTasks = [];

  @override
  Future<Task?> selectById(int id) => _taskResult.future;

  @override
  Stream<List<List<String>>> watchAllTags() => _tagController.stream;

  @override
  Stream<List<Task>> watchAllTasks() => _taskController.stream;

  @override
  Future<List<Task>> selectByParentId(int parentId) async => subTasks;

  void completeTask(Task? task) => _taskResult.complete(task);

  void emitTasks(List<Task> tasks) => _taskController.add(tasks);

  Future<void> dispose() async {
    if (!_taskResult.isCompleted) {
      _taskResult.complete(null);
    }
    await _tagController.close();
    await _taskController.close();
  }
}

class _UnusedTaskContentService implements TaskContentService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingTaskContentService implements TaskContentService {
  String? renamedTitle;
  final List<({int index, CheckPoint value})> submittedCheckpoints = [];

  @override
  Future<TaskMutationResult> rename(
    int taskId,
    String title, {
    int? expectedRevision,
  }) async {
    renamedTitle = title;
    return TaskMutationResult(primaryTaskId: taskId);
  }

  @override
  Future<TaskMutationResult> submitCheckpointAndAppend(
    int taskId,
    int index,
    CheckPoint value, {
    int? expectedRevision,
  }) async {
    submittedCheckpoints.add((index: index, value: value.copyWith()));
    return TaskMutationResult(primaryTaskId: taskId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedTaskClassificationService implements TaskClassificationService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedTaskCompletionService implements TaskCompletionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedTaskCreationService implements TaskCreationService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedTaskOrganizationService implements TaskOrganizationService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedTaskScheduleService implements TaskScheduleService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingTaskScheduleService extends _UnusedTaskScheduleService {
  int? skippedTaskId;
  int? expectedRevision;

  @override
  Future<TaskMutationResult> skipCurrentOccurrence(
    int taskId, {
    int? expectedRevision,
  }) async {
    skippedTaskId = taskId;
    this.expectedRevision = expectedRevision;
    return TaskMutationResult(
      primaryTaskId: taskId,
      revisions: {taskId: (expectedRevision ?? 0) + 1},
    );
  }
}

class _UnusedAttachmentService implements AttachmentService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeChecklistProvider extends ChangeNotifier
    implements ChecklistProvider {
  @override
  List<ChecklistRef> get allCheckLists => [AppConstants.defaultCheckList];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTaskPageProvider extends ChangeNotifier implements TaskPageProvider {
  final TaskPageViewState _viewState = TaskPageViewState(
    visibleRange: TaskVisibleRange.all,
  );

  @override
  TaskPageViewState get viewState => _viewState;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedTaskViewPreferenceRepository
    implements ChecklistViewPreferenceRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedTaskCalendarProjectionService
    implements TaskCalendarProjectionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
