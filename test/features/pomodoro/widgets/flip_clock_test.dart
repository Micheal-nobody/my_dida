import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/pomodoro/widgets/flip_clock.dart';

void main() {
  testWidgets('FlipClock 将时间作为一个完整语义节点提供', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FlipClock(
            totalSeconds: 65,
            style: TextStyle(fontSize: 64),
            backgroundColor: Color(0xFFECEFF1),
            foregroundColor: Colors.black,
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('01:05'), findsOneWidget);
  });

  testWidgets('系统关闭动画时数字立即更新', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    Widget clock(int seconds) => MaterialApp(
      home: Scaffold(
        body: FlipClock(
          totalSeconds: seconds,
          style: const TextStyle(fontSize: 64),
          backgroundColor: const Color(0xFFECEFF1),
          foregroundColor: Colors.black,
        ),
      ),
    );

    await tester.pumpWidget(clock(65));
    await tester.pumpWidget(clock(64));
    await tester.pump();

    expect(find.text('4'), findsNWidgets(2));
    expect(find.text('5'), findsNothing);
  });
}
