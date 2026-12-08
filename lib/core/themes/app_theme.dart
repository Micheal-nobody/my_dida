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
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLowest,
        elevation: 0,
      ),
      extensions: const [AppSemanticColors.light()],
    );
  }

  static ThemeData dark(AppColorPalette palette) {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: palette.seedColor,
          brightness: Brightness.dark,
        ).copyWith(
          primary: palette.seedColor,
          onPrimary: Colors.white,
          primaryContainer: palette.seedColor.withValues(alpha: 0.08),
          onPrimaryContainer: Colors.black54,
          secondary: palette.seedColor.withValues(alpha: 0.54),
          onSecondary: Colors.black54,
          surface: const Color(0xFF121212),
          surfaceContainerLowest: const Color(0xFF1E1E1E),
          surfaceContainer: const Color(0xFF262626),
          surfaceContainerHighest: const Color(0xFF333333),
          onSurface: const Color(0xFFE6E6E6),
          onSurfaceVariant: const Color(0xFFB0B0B0),
          outline: const Color(0xFF6B6B6B),
          outlineVariant: const Color(0xFF3A3A3A),
          error: const Color(0xFFF2B8B5),
          onError: const Color(0xFF601410),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      disabledColor: colorScheme.onSurface.withValues(alpha: 0.38),
      dividerTheme: DividerThemeData(color: colorScheme.outlineVariant),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surfaceContainer,
        foregroundColor: colorScheme.onSurface,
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
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLowest,
        elevation: 0,
      ),
      extensions: [AppSemanticColors.dark()],
    );
  }
}
