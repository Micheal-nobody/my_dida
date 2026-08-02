import 'package:flutter/material.dart';
import 'package:my_dida/core/themes/app_color_palette.dart';

class AppThemeController extends ChangeNotifier {
  AppThemeController({
    AppColorPalette palette = AppColorPalette.blue,
    ThemeMode themeMode = ThemeMode.light,
  }) : _palette = palette,
       _themeMode = themeMode;

  AppColorPalette _palette;
  ThemeMode _themeMode;

  AppColorPalette get palette => _palette;

  ThemeMode get themeMode => _themeMode;

  void setPalette(AppColorPalette palette) {
    if (_palette == palette) return;
    _palette = palette;
    notifyListeners();
  }

  void setThemeMode(ThemeMode themeMode) {
    if (_themeMode == themeMode) return;
    _themeMode = themeMode;
    notifyListeners();
  }
}
