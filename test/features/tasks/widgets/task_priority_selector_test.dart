import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/widgets/selectors/task_priority_selector.dart';

void main() {
  testWidgets('优先级选择器显示传入的当前值', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaskPrioritySelector(
            value: TaskPriority.high,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    final icon = tester.widget<Icon>(find.byIcon(Icons.flag));
    expect(icon.color, TaskPriority.high.color);
  });

  testWidgets('优先级选择器仅通过回调返回用户选择', (tester) async {
    TaskPriority? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaskPrioritySelector(
            value: TaskPriority.none,
            onChanged: (value) => selected = value,
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.flag));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🔴 高优先级'));
    await tester.pumpAndSettle();

    expect(selected, TaskPriority.high);
  });
}
