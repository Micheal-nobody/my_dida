import 'package:flutter/material.dart';

mixin LightTheme {
  // Background colors
  Color get background => Colors.white;

  Color get surface => const Color(0xFFF5F5F5);

  // taskCard Color
  Color get cardBackground => Colors.white;

  Color get cardTagBackground => Colors.grey[200]!;

  Color get cardTagLabel => Colors.grey;

  // Dialog Color
  Color get dialogConfirm => Colors.black;

  Color get dialogCancel => Colors.grey;

  Color get deleteButton => Colors.red;

  // Border colors
  Color get border => const Color(0xFFE0E0E0);

  Color get divider => const Color(0xFFBDBDBD);

  // Text colors
  Color get textPrimary => Colors.black87;

  Color get textSecondary => Colors.black54;

  Color get textDisabled => Colors.black38;

  Color get textOnPrimary => Colors.white;

  // Status colors
  Color get success => Colors.green;

  Color get error => Colors.red;

  Color get warning => Colors.orange;

  Color get info => Colors.grey;
}

mixin OrangePrimaryTheme {
  // Primary colors
  Color get primary => Colors.orange;

  Color get background => primary.withValues(alpha: 0.08);

  // 动态 colors
  Color get selectedColor => primary;

  Color get unselectedLabelColor => Colors.grey;

  Color get iconColor => primary;

  Color get dialogConfirm => primary;

  Color get primaryBackground => primary;

  Color get textOnPrimary => Colors.white;

  Color get iconOnPrimary => Colors.white;
}

abstract class ColorTheme with LightTheme, OrangePrimaryTheme {}

mixin BluePrimaryTheme {
  // Primary colors
  Color get primary => Colors.blue;

  Color get background => primary.withValues(alpha: 0.08);

  // 动态 colors
  Color get selectedColor => primary;

  Color get unselectedLabelColor => Colors.grey;

  Color get iconColor => primary;

  Color get dialogConfirm => primary;

  Color get primaryBackground => primary;

  Color get textOnPrimary => Colors.white;

  Color get iconOnPrimary => Colors.white;
}

/// Default theme implementation
class OrangeColorTheme extends ColorTheme with LightTheme, OrangePrimaryTheme {}

class BlueColorTheme extends ColorTheme with LightTheme, BluePrimaryTheme {}
