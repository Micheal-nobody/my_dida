import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/features/calendar/widgets/calendar_entry_widgets.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:provider/provider.dart';

class _FakeChecklistProvider extends ChangeNotifier
    implements ChecklistProvider {
  @override
  List<ChecklistRef> get allCheckLists => [AppConstants.defaultCheckList];

  @override
  ChecklistRef getById(int? id) => AppConstants.defaultCheckList;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final task = Task(
    name: '任务',
    initialTime: TaskTime(startTime: DateTime(2026, 1, 1, 9)),
  );

  Future<void> pump(WidgetTester tester, Widget child) async {
    final checklistProvider = _FakeChecklistProvider();
    addTearDown(checklistProvider.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider<ChecklistProvider>.value(
              value: checklistProvider,
            ),
          ],
          child: Scaffold(body: child),
        ),
      ),
    );
  }

  testWidgets('时间轴任务使用长按拖动', (tester) async {
    await pump(tester, CalendarTimedTaskEntry(task: task, columnWidth: 120));

    expect(find.byType(LongPressDraggable<Task>), findsOneWidget);
    expect(find.byType(Draggable<Task>), findsNothing);
  });

  testWidgets('全天任务使用长按拖动', (tester) async {
    await pump(
      tester,
      Stack(
        children: [
          CalendarAllDayTaskEntry(
            task: task,
            columnWidth: 120,
            stackIndex: 0,
            slotHeight: 20,
          ),
        ],
      ),
    );

    expect(find.byType(LongPressDraggable<Task>), findsOneWidget);
    expect(find.byType(Draggable<Task>), findsNothing);
  });
}
