import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_creation_service.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/add_task_bottom_sheet.dart';
import 'package:provider/provider.dart';

class _FakeChecklistProvider extends ChangeNotifier
    implements ChecklistProvider {
  @override
  List<ChecklistRef> get allCheckLists => [AppConstants.defaultCheckList];

  @override
  ChecklistRef get currentCheckList => AppConstants.defaultCheckList;

  @override
  ChecklistRef getById(int? id) => AppConstants.defaultCheckList;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCreationService implements TaskCreationService {
  final List<Task> created = [];

  @override
  Future<TaskMutationResult> create(
    Task draft, {
    TaskSchedule? schedule,
  }) async {
    created.add(draft);
    return TaskMutationResult(primaryTaskId: created.length);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('回车创建后保留面板并继承排期', (tester) async {
    final checklistProvider = _FakeChecklistProvider();
    final creation = _FakeCreationService();
    addTearDown(checklistProvider.dispose);
    final startTime = DateTime(2026, 1, 1, 9);

    await tester.pumpWidget(
      MaterialApp(
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider<ChecklistProvider>.value(
              value: checklistProvider,
            ),
            Provider<TaskCreationService>.value(value: creation),
          ],
          child: Scaffold(
            body: AddTaskBottomSheet(
              initTask: Task(
                name: '',
                initialTime: TaskTime(startTime: startTime),
              ),
            ),
          ),
        ),
      ),
    );

    final nameField = find.byType(TextField).first;
    await tester.tap(nameField);
    await tester.pump();
    await tester.enterText(nameField, '任务一');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(creation.created, hasLength(1));
    expect(find.byType(AddTaskBottomSheet), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      isEmpty,
    );

    await tester.enterText(find.byType(TextField).first, '任务二');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(creation.created, hasLength(2));
    expect(creation.created.last.name, '任务二');
    expect(creation.created.last.time.startTime, startTime);
    expect(find.byType(AddTaskBottomSheet), findsOneWidget);
  });
}
