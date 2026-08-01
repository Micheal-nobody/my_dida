import 'package:flutter/material.dart';

enum AppColorPalette {
  blue(Colors.blue),
  orange(Colors.orange);

  const AppColorPalette(this.seedColor);

  final Color seedColor;
}
