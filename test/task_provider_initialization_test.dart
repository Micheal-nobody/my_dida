import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/calendar/services/task_calendar_projection_service.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_view_preference_repository.dart';
import 'package:my_dida/features/tasks/services/task_command_service.dart';

void main() {
  test('标签流首次返回前可以立即生成任务分组，并支持连续更新标签', () {
    final repository = _ControllableTaskRepository();
    final provider = TaskProvider(
      taskRepository: repository,
      taskCommands: _UnusedTaskCommandService(),
      viewPreferenceRepository: _UnusedTaskViewPreferenceRepository(),
      taskCalendarProjectionService: _UnusedTaskCalendarProjectionService(),
    );
    addTearDown(() async {
      provider.dispose();
      await repository.dispose();
    });

    expect(provider.getGroupedCurrentTasks(const []), isNotEmpty);
    expect(provider.globalTags, isEmpty);

    repository.emitTags([
      ['工作', '紧急'],
      ['工作'],
    ]);
    expect(provider.globalTags.toSet(), {'工作', '紧急'});

    repository.emitTags([
      ['生活'],
    ]);
    expect(provider.globalTags, ['生活']);
  });
}

class _ControllableTaskRepository extends TaskRepository {
  final _tagController = StreamController<List<List<String>>>.broadcast(
    sync: true,
  );
  final _taskController = StreamController<List<Task>>.broadcast(sync: true);

  @override
  Stream<List<List<String>>> watchAllTags() => _tagController.stream;

  @override
  Stream<List<Task>> watchAllTasks() => _taskController.stream;

  void emitTags(List<List<String>> tags) => _tagController.add(tags);

  Future<void> dispose() async {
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
