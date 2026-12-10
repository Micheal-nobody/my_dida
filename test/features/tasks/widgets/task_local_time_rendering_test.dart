import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/pages/search_page.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/associate_main_task_dialog.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/task_remind_dialog.dart';
import 'package:provider/provider.dart';

class _FakeTaskProvider extends ChangeNotifier implements TaskProvider {
  _FakeTaskProvider(this.task);

  final Task task;

  @override
  Future<List<Task>> searchIncompleteTasks(String query) async => [task];

  @override
  Future<List<Task>> searchTasks({
    required String query,
    required TaskVisibleRange statusFilter,
    required bool searchInText,
    required bool searchInSubtasks,
    required bool searchInNotes,
  }) async => [task];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeChecklistProvider extends ChangeNotifier
    implements ChecklistProvider {
  @override
  ChecklistRef getById(int? checklistId) =>
      ChecklistRef(id: checklistId ?? 1, name: '收集箱');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    await getIt.reset();
    getIt.registerSingleton<AppMessageService>(AppMessageService());
  });

  tearDown(getIt.reset);

  testWidgets('提醒弹窗直接展示任务本地日期与时间，不发生偏移', (tester) async {
    final task = Task(
      name: '深夜任务',
      initialTime: TaskTime(startTime: DateTime(2026, 8, 1, 23, 30)),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TaskRemindDialog(task: task)),
      ),
    );

    expect(find.textContaining('8月1日,23:30'), findsOneWidget);
    expect(find.textContaining('8月2日'), findsNothing);
  });

  testWidgets('提醒弹窗保留全天任务的本地日期', (tester) async {
    final allDay = Task(
      name: '全天任务',
      initialTime: TaskTime(startTime: DateTime(2026, 8, 3), isAllDay: true),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TaskRemindDialog(task: allDay)),
      ),
    );

    expect(find.textContaining('8月3日'), findsOneWidget);
  });

  testWidgets('关联主任务弹窗直接格式化任务本地时间', (tester) async {
    final candidate = Task(
      name: '候选任务',
      initialTime: TaskTime(startTime: DateTime(2026, 8, 1, 23, 30)),
    )..id = 2;
    final provider = _FakeTaskProvider(candidate);

    await tester.pumpWidget(
      ChangeNotifierProvider<TaskProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: AssociateMainTaskDialog(
              currentTask: Task(name: '当前任务')..id = 1,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('08-01 23:30'), findsOneWidget);
    expect(find.text('08-02 00:30'), findsNothing);
  });

  testWidgets('搜索结果直接展示任务本地日期', (tester) async {
    final task = Task(
      name: '深夜搜索任务',
      initialTime: TaskTime(startTime: DateTime(2036, 8, 1, 23, 30)),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TaskProvider>.value(
            value: _FakeTaskProvider(task),
          ),
          ChangeNotifierProvider<ChecklistProvider>.value(
            value: _FakeChecklistProvider(),
          ),
        ],
        child: const MaterialApp(home: SearchPage()),
      ),
    );
    await tester.enterText(find.byType(TextField), '深夜');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text('8月1日'), findsOneWidget);
    expect(find.text('8月2日'), findsNothing);
  });
}
