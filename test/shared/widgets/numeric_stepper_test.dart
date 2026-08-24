import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/shared/widgets/numeric_stepper.dart';

void main() {
  Widget app(NumericStepper stepper) => MaterialApp(
    home: Scaffold(
      body: Column(
        children: [
          stepper,
          const TextField(key: Key('other')),
        ],
      ),
    ),
  );

  testWidgets('显示初始值、单位和错误文本', (tester) async {
    final controller = TextEditingController(text: '3');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      app(
        NumericStepper(controller: controller, label: '次', errorText: '数值无效'),
      ),
    );
    expect(controller.text, '3');
    expect(find.text('次'), findsOneWidget);
    expect(find.text('数值无效'), findsOneWidget);
  });

  testWidgets('按步长加减并限制在上下限内', (tester) async {
    final controller = TextEditingController(text: '3');
    final changes = <String>[];
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      app(
        NumericStepper(
          controller: controller,
          label: '次',
          max: 5,
          step: 2,
          onChanged: changes.add,
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    expect(controller.text, '5');
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    expect(controller.text, '5');
    await tester.tap(find.byIcon(Icons.remove_circle_outline));
    expect(controller.text, '3');
    await tester.tap(find.byIcon(Icons.remove_circle_outline));
    await tester.tap(find.byIcon(Icons.remove_circle_outline));
    expect(controller.text, '1');
    expect(changes, ['5', '3', '1']);
  });

  testWidgets('只接受数字输入并通知变更', (tester) async {
    final controller = TextEditingController(text: '1');
    final changes = <String>[];
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      app(
        NumericStepper(
          controller: controller,
          label: '次',
          onChanged: changes.add,
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, '12a');
    expect(controller.text, '12');
    expect(changes, contains('12'));
  });

  testWidgets('失焦时修正空值和越界值', (tester) async {
    final controller = TextEditingController(text: '2');
    final changes = <String>[];
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      app(
        NumericStepper(
          controller: controller,
          label: '次',
          max: 5,
          onChanged: changes.add,
        ),
      ),
    );
    final input = find.byType(TextField).first;
    await tester.enterText(input, '');
    await tester.tap(find.byKey(const Key('other')));
    await tester.pump();
    expect(controller.text, '1');
    await tester.tap(input);
    await tester.enterText(input, '9');
    await tester.tap(find.byKey(const Key('other')));
    await tester.pump();
    expect(controller.text, '5');
    expect(changes, containsAllInOrder(['', '1', '9', '5']));
  });
}
