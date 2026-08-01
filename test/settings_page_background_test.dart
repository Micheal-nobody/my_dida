import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('设置页面及子页面不覆盖 Scaffold 的主题背景', () {
    const pagePaths = [
      'lib/features/settings/pages/settings_page.dart',
      'lib/features/settings/pages/sidebar_settings_page.dart',
      'lib/features/settings/pages/smart_lists_settings_page.dart',
    ];

    for (final path in pagePaths) {
      final source = File(path).readAsStringSync();
      expect(
        source,
        isNot(
          contains('backgroundColor: Theme.of(context).colorScheme.surface'),
        ),
        reason: '$path 应由 Material 主题控制 Scaffold 背景',
      );
    }
  });
}
