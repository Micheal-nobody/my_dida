import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_timezone.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';

class SidebarConfigProvider with ChangeNotifier {
  SidebarConfigProvider({
    Future<String> Function()? deviceTimezoneProvider,
    Future<void> Function()? reconcileReminders,
  }) : _isar = getIt<Isar>(),
       _deviceTimezoneProvider =
           deviceTimezoneProvider ?? _readPlatformTimezone,
       _reconcileReminders = reconcileReminders ?? _noOp {
    loadConfig();
  }

  final Isar _isar;
  final Future<String> Function() _deviceTimezoneProvider;
  final Future<void> Function() _reconcileReminders;
  SidebarConfig _config = SidebarConfig();

  SidebarConfig get config => _config;

  Future<void> loadConfig() async {
    final existing = await _isar.sidebarConfigs.where().findFirst();
    if (existing != null) {
      _config = existing;
    } else {
      final deviceTimezone = await resolveDeviceTimezone();
      _config
        ..initialDeviceTimezone = deviceTimezone
        ..fixedTaskTimezone = deviceTimezone;
      await _isar.writeTxn(() async {
        await _isar.sidebarConfigs.put(_config);
      });
    }
    notifyListeners();
  }

  Future<void> updateConfig(SidebarConfig newConfig) async {
    await _isar.writeTxn(() async {
      await _isar.sidebarConfigs.put(newConfig);
    });
    _config = newConfig;
    notifyListeners();
  }

  Future<void> updateTheme(AppTheme theme) async {
    _config.theme = theme;
    await updateConfig(_config);
  }

  Future<void> updateLanguage(AppLanguage language) async {
    _config.language = language;
    await updateConfig(_config);
  }

  Future<void> updateModuleVisibility({
    bool? showProfile,
    bool? showSearch,
    bool? showSmartLists,
    bool? showCustomLists,
    bool? showTags,
    bool? showFilters,
  }) async {
    if (showProfile != null) _config.showProfile = showProfile;
    if (showSearch != null) _config.showSearch = showSearch;
    if (showSmartLists != null) _config.showSmartLists = showSmartLists;
    if (showCustomLists != null) _config.showCustomLists = showCustomLists;
    if (showTags != null) _config.showTags = showTags;
    if (showFilters != null) _config.showFilters = showFilters;
    await updateConfig(_config);
  }

  Future<void> updateSmartListShowOption({
    SmartListShowOption? todayShowOption,
    SmartListShowOption? tomorrowShowOption,
    SmartListShowOption? nextSevenDaysShowOption,
    SmartListShowOption? inboxShowOption,
    SmartListShowOption? allShowOption,
    SmartListShowOption? completedShowOption,
    SmartListShowOption? trashShowOption,
  }) async {
    if (todayShowOption != null) _config.todayShowOption = todayShowOption;
    if (tomorrowShowOption != null) {
      _config.tomorrowShowOption = tomorrowShowOption;
    }
    if (nextSevenDaysShowOption != null) {
      _config.nextSevenDaysShowOption = nextSevenDaysShowOption;
    }
    if (inboxShowOption != null) _config.inboxShowOption = inboxShowOption;
    if (allShowOption != null) _config.allShowOption = allShowOption;
    if (completedShowOption != null) {
      _config.completedShowOption = completedShowOption;
    }
    if (trashShowOption != null) _config.trashShowOption = trashShowOption;
    await updateConfig(_config);
  }

  Future<void> updateDefaultChecklistId(int id) async {
    _config.defaultChecklistId = id;
    await updateConfig(_config);
  }

  Future<String> resolveDeviceTimezone() async {
    try {
      final value = await _deviceTimezoneProvider();
      return TaskTimezone.normalizeOrFallback(value);
    } catch (_) {
      return TaskTimezone.fallback;
    }
  }

  Future<String> resolveDefaultTaskTimezone() async =>
      _config.defaultTaskTimezoneMode == DefaultTaskTimezoneMode.fixed
      ? _config.fixedTaskTimezone
      : resolveDeviceTimezone();

  Future<void> updateDefaultTaskTimezone({
    required DefaultTaskTimezoneMode mode,
    String? fixedTimezone,
  }) async {
    final timezone = mode == DefaultTaskTimezoneMode.fixed
        ? fixedTimezone ?? _config.fixedTaskTimezone
        : await resolveDeviceTimezone();
    final domain = TaskTimeDomain();
    if (!domain.isValidTimezone(timezone)) {
      throw TaskTimeDomainException('无效的 IANA 时区：$timezone');
    }
    final tasks = await _isar.tasks.where().findAll();
    for (final task in tasks) {
      task.time = task.time.copyWith(timezone: timezone);
      task.time.validate();
    }
    final oldMode = _config.defaultTaskTimezoneMode;
    final oldTimezone = _config.fixedTaskTimezone;
    try {
      _config
        ..defaultTaskTimezoneMode = mode
        ..fixedTaskTimezone = timezone;
      await _isar.writeTxn(() async {
        await _isar.tasks.putAll(tasks);
        await _isar.sidebarConfigs.put(_config);
      });
    } on Object {
      _config
        ..defaultTaskTimezoneMode = oldMode
        ..fixedTaskTimezone = oldTimezone;
      rethrow;
    }
    notifyListeners();
    await _reconcileReminders();
  }

  Future<void> updateUseFloatingTaskTime(bool enabled) async {
    final timezone = await resolveDefaultTaskTimezone();
    final domain = TaskTimeDomain();
    final tasks = await _isar.tasks.where().findAll();
    for (final task in tasks) {
      final source = task.time;
      if (source.mode == TaskTimeMode.allDay) {
        task.time = source.copyWith(timezone: timezone, isFloating: false);
      } else if (enabled && source.mode == TaskTimeMode.fixed) {
        task.time = TaskTime(
          startTime: source.startTime == null
              ? null
              : domain.utcToWall(source.startTime!, source.timezone),
          endTime: source.endTime == null
              ? null
              : domain.utcToWall(source.endTime!, source.timezone),
          timezone: timezone,
          isFloating: true,
        );
      } else if (!enabled && source.mode == TaskTimeMode.floating) {
        task.time = TaskTime(
          startTime: source.startTime == null
              ? null
              : domain.resolveAutomaticOccurrence(source.startTime!, timezone),
          endTime: source.endTime == null
              ? null
              : domain.resolveAutomaticOccurrence(source.endTime!, timezone),
          timezone: timezone,
        );
      } else {
        task.time = source.copyWith(timezone: timezone);
      }
      task.time.validate();
    }
    final oldValue = _config.useFloatingTaskTime;
    try {
      _config.useFloatingTaskTime = enabled;
      await _isar.writeTxn(() async {
        await _isar.tasks.putAll(tasks);
        await _isar.sidebarConfigs.put(_config);
      });
    } on Object {
      _config.useFloatingTaskTime = oldValue;
      rethrow;
    }
    notifyListeners();
    await _reconcileReminders();
  }

  static Future<String> _readPlatformTimezone() async =>
      (await FlutterTimezone.getLocalTimezone()).identifier;

  static Future<void> _noOp() async {}

  Future<void> updateQuadrantHideCompleted(bool hide) async {
    _config.quadrantHideCompleted = hide;
    await updateConfig(_config);
  }

  Future<void> updateFourQuadrantsVisibility(bool visible) async {
    _config.showFourQuadrants = visible;
    await updateConfig(_config);
  }
}
