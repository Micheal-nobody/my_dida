import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/widgets/task/task_list_view.dart';

void main() {
  Future<void> pumpSwipeArea(
    WidgetTester tester, {
    required VoidCallback onSwipeRight,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: TaskAreaBlankSpace(onSwipeRight: onSwipeRight)),
    ),
  );

  testWidgets('空白任务区域从左向右滑动时打开抽屉', (tester) async {
    var openCount = 0;
    await pumpSwipeArea(tester, onSwipeRight: () => openCount++);

    await tester.fling(
      find.byKey(const ValueKey('task_area_blank_swipe')),
      const Offset(240, 0),
      800,
    );
    await tester.pumpAndSettle();

    expect(openCount, 1);
  });

  testWidgets('空白任务区域从右向左滑动时不打开抽屉', (tester) async {
    var openCount = 0;
    await pumpSwipeArea(tester, onSwipeRight: () => openCount++);

    await tester.fling(
      find.byKey(const ValueKey('task_area_blank_swipe')),
      const Offset(-240, 0),
      800,
    );
    await tester.pumpAndSettle();

    expect(openCount, 0);
  });
}
