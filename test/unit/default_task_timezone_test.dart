import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';

void main() {
  late Isar isar;
  late Directory directory;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await getIt.reset();
    directory = await Directory.systemTemp.createTemp('timezone_setting_test_');
    isar = await Isar.open(
      [SidebarConfigSchema],
      directory: directory.path,
      name: 'timezone_${DateTime.now().microsecondsSinceEpoch}',
    );
    getIt.registerSingleton<Isar>(isar);
  });

  tearDown(() async {
    await getIt.reset();
    await isar.close(deleteFromDisk: true);
    directory.deleteSync(recursive: true);
  });

  test('首次初始化为设备 IANA 时区并默认跟随设备', () async {
    final provider = SidebarConfigProvider(
      deviceTimezoneProvider: () async => 'America/Los_Angeles',
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(
      provider.config.defaultTaskTimezoneMode,
      DefaultTaskTimezoneMode.followDevice,
    );
    expect(provider.config.initialDeviceTimezone, 'America/Los_Angeles');
    expect(await provider.resolveDefaultTaskTimezone(), 'America/Los_Angeles');
  });

  test('跟随设备每次解析，固定模式保持选择值', () async {
    var device = 'Europe/Berlin';
    final provider = SidebarConfigProvider(
      deviceTimezoneProvider: () async => device,
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await provider.resolveDefaultTaskTimezone(), 'Europe/Berlin');
    device = 'Asia/Tokyo';
    expect(await provider.resolveDefaultTaskTimezone(), 'Asia/Tokyo');
    await provider.updateDefaultTaskTimezone(
      mode: DefaultTaskTimezoneMode.fixed,
      fixedTimezone: 'America/New_York',
    );
    device = 'UTC';
    expect(await provider.resolveDefaultTaskTimezone(), 'America/New_York');
  });

  test('设备时区读取失败时回退 UTC', () async {
    final provider = SidebarConfigProvider(
      deviceTimezoneProvider: () async => throw StateError('unavailable'),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await provider.resolveDefaultTaskTimezone(), 'UTC');
  });
}
