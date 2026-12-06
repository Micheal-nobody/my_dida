import 'package:flutter/material.dart';
import 'package:my_dida/core/themes/app_color_palette.dart';

class AppThemeController extends ChangeNotifier {
  AppThemeController({AppColorPalette palette = AppColorPalette.blue})
    : _palette = palette;

  AppColorPalette _palette;

  AppColorPalette get palette => _palette;

  void setPalette(AppColorPalette palette) {
    if (_palette == palette) return;
    _palette = palette;
    notifyListeners();
  }
}
