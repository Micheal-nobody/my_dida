import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/themes/app_color_palette.dart';
import 'package:my_dida/core/themes/app_theme.dart';

void main() {
  test('深色主题使用深色 ColorScheme，且 Scaffold 背景跟随 surface', () {
    final theme = AppTheme.dark(AppColorPalette.blue);

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, theme.colorScheme.surface);
  });
}
