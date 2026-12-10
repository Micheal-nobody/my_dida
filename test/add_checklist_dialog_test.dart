import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/widgets/add_checklist_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await getIt.reset();
    getIt.registerSingleton<AppMessageService>(AppMessageService());
  });

  tearDown(getIt.reset);

  Future<void> pumpDialog(
    WidgetTester tester, {
    Color color = Colors.blue,
    Size size = const Size(400, 800),
  }) async {
    await tester.binding.setSurfaceSize(size);
    Future<void> resetSurfaceSize() => tester.binding.setSurfaceSize(null);
    addTearDown(resetSurfaceSize);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AddChecklistDialog(
            checklist: ChecklistRef(id: 7, name: '测试清单', color: color),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('预设颜色按五个色系行展示且小屏无溢出', (tester) async {
    await pumpDialog(tester, size: const Size(320, 640));

    for (final label in ['红橙', '紫色', '蓝青', '绿黄', '中性']) {
      expect(find.byKey(Key('color_group_$label')), findsOneWidget);
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('编辑态显示选中对勾并在深浅颜色间切换对勾颜色', (tester) async {
    await pumpDialog(tester);

    Icon selectedCheck() =>
        tester.widget<Icon>(find.byKey(const Key('selected_color_check')));

    expect(selectedCheck().color, Colors.white);

    await tester.tap(
      find.byKey(Key('preset_color_${Colors.yellow.toARGB32()}')),
    );
    await tester.pump();

    expect(find.byKey(const Key('selected_color_check')), findsOneWidget);
    expect(selectedCheck().color, Colors.black);
  });

  testWidgets('取消自定义颜色时保留原选择', (tester) async {
    await pumpDialog(tester, color: Colors.red);

    final customButton = find.byKey(const Key('custom_color_button'));
    await tester.ensureVisible(customButton);
    await tester.tap(customButton);
    await tester.pumpAndSettle();
    expect(find.text('自定义颜色'), findsNWidgets(2));

    await tester.tap(find.text('取消').last);
    await tester.pumpAndSettle();

    final redSwatch = find.byKey(Key('preset_color_${Colors.red.toARGB32()}'));
    expect(
      find.descendant(
        of: redSwatch,
        matching: find.byKey(const Key('selected_color_check')),
      ),
      findsOneWidget,
    );
  });

  testWidgets('确认色盘选择后自定义颜色预览显示选中标志', (tester) async {
    await pumpDialog(tester);

    final customButton = find.byKey(const Key('custom_color_button'));
    await tester.ensureVisible(customButton);
    await tester.tap(customButton);
    await tester.pumpAndSettle();

    final picker = find.byType(ColorPicker);
    final pickerRect = tester.getRect(picker);
    await tester.tapAt(Offset(pickerRect.left + 40, pickerRect.top + 40));
    await tester.pump();
    await tester.tap(find.byKey(const Key('confirm_custom_color')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('custom_color_preview')),
        matching: find.byKey(const Key('selected_color_check')),
      ),
      findsOneWidget,
    );
  });
}
