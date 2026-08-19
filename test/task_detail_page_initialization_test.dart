import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/checklist/repositories/checklist_view_preference_repository.dart';
import 'package:my_dida/features/tasks/models/task.dart';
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
}

class _DelayedTaskRepository extends TaskRepository {
  final _taskResult = Completer<Task?>();
  final _tagController = StreamController<List<List<String>>>.broadcast();
  final _taskController = StreamController<List<Task>>.broadcast();

  @override
  Future<Task?> selectById(int id) => _taskResult.future;

  @override
  Stream<List<List<String>>> watchAllTags() => _tagController.stream;

  @override
  Stream<List<Task>> watchAllTasks() => _taskController.stream;

  @override
  Future<List<Task>> selectByParentId(int parentId) async => [];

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

class _UnusedAttachmentService implements AttachmentService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeChecklistProvider extends ChangeNotifier
    implements ChecklistProvider {
  @override
  List<ChecklistVO> get allCheckLists => [AppConstants.defaultCheckList];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTaskPageProvider extends ChangeNotifier implements TaskPageProvider {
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
