import 'package:flutter/material.dart';
import 'package:my_dida/core/themes/app_color_palette.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';

abstract final class AppTheme {
  static ThemeData light(AppColorPalette palette) {
    final primary = palette.seedColor;
    final primaryTint = Color.alphaBlend(
      primary.withValues(alpha: 0.08),
      Colors.white,
    );
    final colorScheme = ColorScheme.light(
      primary: primary,
      primaryContainer: primaryTint,
      onPrimaryContainer: Colors.black87,
      secondary: primary,
      onSecondary: Colors.white,
      surface: primaryTint,
      surfaceContainerLowest: Colors.white,
      surfaceContainer: const Color(0xFFF5F5F5),
      surfaceContainerHighest: const Color(0xFFEEEEEE),
      onSurface: Colors.black87,
      onSurfaceVariant: Colors.black54,
      error: Colors.red,
      outline: const Color(0xFFBDBDBD),
      outlineVariant: const Color(0xFFE0E0E0),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      disabledColor: Colors.black38,
      dividerTheme: DividerThemeData(color: colorScheme.outline),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colorScheme.primary
              : null,
        ),
      ),
      extensions: const [AppSemanticColors.light()],
    );
  }
}
