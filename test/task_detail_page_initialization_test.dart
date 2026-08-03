import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_view_preference_repository.dart';
import 'package:my_dida/features/tasks/services/task_command_service.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('任务详情页异步加载任务时遵守同步 initState 生命周期', (tester) async {
    final repository = _DelayedTaskRepository();
    final taskCommands = _UnusedTaskCommandService();
    final taskProvider = TaskProvider(
      taskRepository: repository,
      taskCommands: taskCommands,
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
          Provider<TaskCommandService>.value(value: taskCommands),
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

  void completeTask(Task? task) => _taskResult.complete(task);

  Future<void> dispose() async {
    if (!_taskResult.isCompleted) {
      _taskResult.complete(null);
    }
    await _tagController.close();
    await _taskController.close();
  }
}

class _UnusedTaskCommandService implements TaskCommandService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedTaskViewPreferenceRepository
    implements TaskViewPreferenceRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedTaskCalendarProjectionService
    implements TaskCalendarProjectionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
