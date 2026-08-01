import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/themes/app_color_palette.dart';
import 'package:my_dida/core/themes/app_theme.dart';
import 'package:my_dida/shared/widgets/selection_row.dart';

void main() {
  testWidgets('选中状态跟随当前主题主色', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppColorPalette.blue),
        home: Scaffold(
          body: SelectionRow(
            icon: Icons.access_time,
            label: '时间',
            value: '00:09',
            valueColor: Colors.blue,
            isSelected: true,
            onTap: () {},
          ),
        ),
      ),
    );

    expect(
      tester.widget<Icon>(find.byIcon(Icons.access_time)).color,
      Colors.blue,
    );
    expect(tester.widget<Text>(find.text('时间')).style?.color, Colors.blue);
    expect(tester.widget<Text>(find.text('00:09 >')).style?.color, Colors.blue);

    final selectedBackground = find.byWidgetPredicate((widget) {
      if (widget case Container(decoration: final BoxDecoration decoration)) {
        return decoration.color == Colors.blue.withValues(alpha: 0.1);
      }
      return false;
    });
    expect(selectedBackground, findsOneWidget);
  });
}
