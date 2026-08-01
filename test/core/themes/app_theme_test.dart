import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/themes/app_color_palette.dart';
import 'package:my_dida/core/themes/app_theme.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';

void main() {
  group('AppTheme', () {
    test('蓝色配色生成完整的标准语义色', () {
      final theme = AppTheme.light(AppColorPalette.blue);

      expect(theme.colorScheme.primary, Colors.blue);
      expect(theme.colorScheme.onPrimary, Colors.white);
      expect(theme.colorScheme.onSurface, Colors.black87);
      expect(theme.colorScheme.onSurfaceVariant, Colors.black54);
      expect(theme.colorScheme.error, Colors.red);
      expect(theme.colorScheme.outlineVariant, const Color(0xFFE0E0E0));
    });

    test('页面背景是不透明的冷白色', () {
      final theme = AppTheme.light(AppColorPalette.blue);
      final background = theme.scaffoldBackgroundColor;

      expect(background.a, 1);
      expect(background.computeLuminance(), greaterThan(0.8));
      expect(background.b, greaterThanOrEqualTo(background.r));
    });

    test('橙色配色只替换品牌主色', () {
      final theme = AppTheme.light(AppColorPalette.orange);

      expect(theme.colorScheme.primary, Colors.orange);
      expect(theme.colorScheme.onPrimary, Colors.white);
      expect(theme.colorScheme.error, Colors.red);
    });

    test('提供成功与警告产品语义色', () {
      final theme = AppTheme.light(AppColorPalette.blue);
      final semantic = theme.extension<AppSemanticColors>();

      expect(semantic, isNotNull);
      expect(semantic!.success, Colors.green);
      expect(semantic.warning, Colors.orange);
    });
  });
}
