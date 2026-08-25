import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';

void main() {
  late Isar isar;
  late Directory directory;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await getIt.reset();
    directory = await Directory.systemTemp.createTemp('timezone_setting_test_');
    isar = await Isar.open(
      [SidebarConfigSchema, TaskSchema],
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

  test('设备返回无效时区时回退 UTC', () async {
    final provider = SidebarConfigProvider(
      deviceTimezoneProvider: () async => 'Mars/Olympus',
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await provider.resolveDefaultTaskTimezone(), 'UTC');
    expect(provider.config.initialDeviceTimezone, 'UTC');
    expect(provider.config.fixedTaskTimezone, 'UTC');
  });

  test('Isar 中的缺省任务时区稳定往返为 UTC', () async {
    final task = Task(name: '缺省时区');
    await isar.writeTxn(() => isar.tasks.put(task));

    final restored = await isar.tasks.get(task.id);

    expect(restored!.time.timezone, 'UTC');
  });

  test('修改任务时区会更新全部任务但保留固定任务的真实时刻', () async {
    final instant = DateTime.utc(2026, 7, 30, 1);
    final task = Task(
      name: '固定任务',
      initialTime: TaskTime(startTime: instant, timezone: 'Asia/Shanghai'),
    );
    await isar.writeTxn(() => isar.tasks.put(task));
    final provider = SidebarConfigProvider(
      deviceTimezoneProvider: () async => 'Asia/Shanghai',
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    await provider.updateDefaultTaskTimezone(
      mode: DefaultTaskTimezoneMode.fixed,
      fixedTimezone: 'Europe/London',
    );

    final updated = await isar.tasks.get(task.id);
    expect(updated!.time.timezone, 'Europe/London');
    expect(updated.time.startTime, instant);
  });

  test('开启和关闭浮动时间都保留用户看到的墙上时间', () async {
    final task = Task(
      name: '九点任务',
      initialTime: TaskTime(
        startTime: DateTime.utc(2026, 7, 30, 1),
        timezone: 'Asia/Shanghai',
      ),
    );
    await isar.writeTxn(() => isar.tasks.put(task));
    final provider = SidebarConfigProvider(
      deviceTimezoneProvider: () async => 'Asia/Shanghai',
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    await provider.updateUseFloatingTaskTime(true);
    var updated = await isar.tasks.get(task.id);
    expect(updated!.time.isFloating, isTrue);
    expect(updated.time.startTime, DateTime.utc(2026, 7, 30, 9));

    await provider.updateUseFloatingTaskTime(false);
    updated = await isar.tasks.get(task.id);
    expect(updated!.time.isFloating, isFalse);
    expect(updated.time.startTime, DateTime.utc(2026, 7, 30, 1));
  });
}
