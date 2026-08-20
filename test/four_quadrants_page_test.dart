import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/themes/app_color_palette.dart';
import 'package:my_dida/core/themes/app_theme.dart' as app_theme;
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/pages/four_quadrants_page.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/services/task_classification_service.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:provider/provider.dart';

class FakeTaskProvider extends ChangeNotifier implements TaskProvider {
  FakeTaskProvider(this._mockTasks);

  final List<Task> _mockTasks;

  @override
  Stream<List<Task>> watchAllTasks() => Stream.value(_mockTasks);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeSidebarConfigProvider extends ChangeNotifier
    implements SidebarConfigProvider {
  FakeSidebarConfigProvider(this.config);

  @override
  SidebarConfig config;

  @override
  Future<void> updateQuadrantHideCompleted(bool hide) async {
    config.quadrantHideCompleted = hide;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeTaskClassificationService implements TaskClassificationService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeTaskCompletionService implements TaskCompletionService {
  FakeTaskCompletionService(this.updates);

  final List<(int, bool)> updates;

  @override
  Future<TaskMutationResult> setCompleted(
    int taskId,
    bool completed, {
    int? expectedRevision,
  }) async {
    updates.add((taskId, completed));
    return TaskMutationResult(primaryTaskId: taskId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('FourQuadrantsPage builds tasks and toggles task completion', (
    tester,
  ) async {
    final tasks = [
      Task(
        name: '高优先级任务',
        priority: TaskPriority.high,
        initialTime: TaskTime(isAllDay: true),
      ),
      Task(
        name: '中优先级任务',
        priority: TaskPriority.medium,
        initialTime: TaskTime(isAllDay: true),
      ),
    ];

    final fakeTaskProvider = FakeTaskProvider(tasks);
    final completionUpdates = <(int, bool)>[];
    final fakeSidebarProvider = FakeSidebarConfigProvider(
      SidebarConfig(quadrantHideCompleted: false),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TaskProvider>.value(value: fakeTaskProvider),
          ChangeNotifierProvider<SidebarConfigProvider>.value(
            value: fakeSidebarProvider,
          ),
          Provider<TaskClassificationService>.value(
            value: FakeTaskClassificationService(),
          ),
          Provider<TaskCompletionService>.value(
            value: FakeTaskCompletionService(completionUpdates),
          ),
        ],
        child: MaterialApp(
          theme: app_theme.AppTheme.light(AppColorPalette.orange),
          home: const FourQuadrantsPage(),
        ),
      ),
    );

    // 等待异步 Stream 数据
    await tester.pumpAndSettle();

    // 验证页面标题
    expect(find.text('四象限'), findsOneWidget);

    // 验证任务是否正确被渲染
    expect(find.text('高优先级任务'), findsOneWidget);
    expect(find.text('中优先级任务'), findsOneWidget);

    // 通过 Key 找到高优先级任务的方框并点击
    final checkboxFinder = find.byKey(const ValueKey('task_checkbox_高优先级任务'));
    expect(checkboxFinder, findsOneWidget);

    await tester.tap(checkboxFinder);
    await tester.pumpAndSettle();

    expect(completionUpdates.length, 1);
    final update = completionUpdates.first;
    expect(update.$1, tasks.first.id);
    expect(update.$2, true); // 原始状态是未完成，点击后变为已完成
  });
}
