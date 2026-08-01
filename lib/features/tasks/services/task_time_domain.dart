import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

enum LocalTimeResolutionKind { unique, nonexistent, ambiguous }

class LocalTimeCandidate {
  const LocalTimeCandidate({required this.utc, required this.offset});

  final DateTime utc;
  final Duration offset;
}

class LocalTimeResolution {
  const LocalTimeResolution(this.kind, this.candidates);

  final LocalTimeResolutionKind kind;
  final List<LocalTimeCandidate> candidates;
}

class TaskTimeDomainException implements Exception {
  const TaskTimeDomainException(this.message);

  final String message;

  @override
  String toString() => message;
}

class TaskTimeDomain {
  TaskTimeDomain() {
    ensureInitialized();
  }

  static bool _initialized = false;

  static void ensureInitialized() {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    _initialized = true;
  }

  List<String> get timezoneNames {
    ensureInitialized();
    final names = tz.timeZoneDatabase.locations.keys.toList()..sort();
    return names;
  }

  bool isValidTimezone(String name) {
    ensureInitialized();
    try {
      tz.getLocation(name);
      return true;
    } catch (_) {
      return false;
    }
  }

  Duration timezoneOffsetAt(String name, DateTime instant) {
    ensureInitialized();
    return tz.TZDateTime.from(
      instant.toUtc(),
      tz.getLocation(name),
    ).timeZoneOffset;
  }

  LocalTimeResolution resolveLocal(DateTime wallTime, String timezone) {
    ensureInitialized();
    if (!isValidTimezone(timezone)) {
      throw TaskTimeDomainException('无效的 IANA 时区：$timezone');
    }
    final location = tz.getLocation(timezone);
    final nominal = DateTime.utc(
      wallTime.year,
      wallTime.month,
      wallTime.day,
      wallTime.hour,
      wallTime.minute,
      wallTime.second,
      wallTime.millisecond,
      wallTime.microsecond,
    );
    final candidates = <LocalTimeCandidate>[];
    for (
      var offsetMinutes = -14 * 60;
      offsetMinutes <= 14 * 60;
      offsetMinutes++
    ) {
      final utc = nominal.subtract(Duration(minutes: offsetMinutes));
      final local = tz.TZDateTime.from(utc, location);
      if (_sameWallTime(local, wallTime) &&
          local.timeZoneOffset.inMinutes == offsetMinutes) {
        candidates.add(
          LocalTimeCandidate(utc: utc, offset: local.timeZoneOffset),
        );
      }
    }
    candidates.sort((a, b) => a.utc.compareTo(b.utc));
    return LocalTimeResolution(
      candidates.isEmpty
          ? LocalTimeResolutionKind.nonexistent
          : candidates.length == 1
          ? LocalTimeResolutionKind.unique
          : LocalTimeResolutionKind.ambiguous,
      candidates,
    );
  }

  DateTime localToUtc(
    DateTime wallTime,
    String timezone, {
    int? preferredUtcOffsetMinutes,
    bool chooseFirstWhenAmbiguous = false,
    bool shiftForwardThroughGap = false,
  }) {
    var attempted = wallTime;
    var resolution = resolveLocal(attempted, timezone);
    if (resolution.kind == LocalTimeResolutionKind.nonexistent &&
        shiftForwardThroughGap) {
      LocalTimeResolution? before;
      LocalTimeResolution? after;
      for (var minutes = 1; minutes <= 180; minutes++) {
        before ??= _validResolution(
          wallTime.subtract(Duration(minutes: minutes)),
          timezone,
        );
        after ??= _validResolution(
          wallTime.add(Duration(minutes: minutes)),
          timezone,
        );
        if (before != null && after != null) break;
      }
      if (before != null && after != null) {
        final gap =
            after.candidates.first.offset - before.candidates.first.offset;
        attempted = wallTime.add(gap.abs());
        resolution = resolveLocal(attempted, timezone);
      }
    }
    if (resolution.kind == LocalTimeResolutionKind.nonexistent) {
      throw const TaskTimeDomainException('该当地时刻因夏令时跳变而不存在，请选择其他时间');
    }
    if (preferredUtcOffsetMinutes != null) {
      final selected = resolution.candidates.where(
        (item) => item.offset.inMinutes == preferredUtcOffsetMinutes,
      );
      if (selected.isNotEmpty) return selected.first.utc;
    }
    if (resolution.kind == LocalTimeResolutionKind.ambiguous &&
        !chooseFirstWhenAmbiguous) {
      throw const TaskTimeDomainException('该当地时刻出现两次，请明确选择 UTC 偏移');
    }
    return resolution.candidates.first.utc;
  }

  LocalTimeResolution? _validResolution(DateTime wallTime, String timezone) {
    final result = resolveLocal(wallTime, timezone);
    return result.candidates.isEmpty ? null : result;
  }

  DateTime utcToWall(DateTime instant, String timezone) {
    ensureInitialized();
    final local = tz.TZDateTime.from(instant.toUtc(), tz.getLocation(timezone));
    return _wall(local);
  }

  TaskTime changeMode(
    TaskTime source,
    TaskTimeMode target, {
    DateTime? startWallTime,
    DateTime? endWallTime,
    int? startUtcOffsetMinutes,
    int? endUtcOffsetMinutes,
  }) {
    if (source.mode == target) return source.copyWith();
    DateTime? start = source.startTime;
    DateTime? end = source.endTime;
    if (target == TaskTimeMode.floating) {
      if (source.mode == TaskTimeMode.allDay) {
        if (source.scheduleKind != TaskScheduleKind.unscheduled &&
            endWallTime == null) {
          throw const TaskTimeDomainException('全天转非全天时必须选择时分');
        }
        start = source.startTime == null ? null : startWallTime;
        end = source.endTime == null ? null : endWallTime;
      }
      if (source.mode == TaskTimeMode.fixed) {
        start = start == null ? null : utcToWall(start, source.timezone);
        end = end == null ? null : utcToWall(end, source.timezone);
      }
      return TaskTime(
        startTime: _canonicalWall(start),
        endTime: _canonicalWall(end),
        timezone: source.timezone,
        isFloating: true,
      );
    }
    if (target == TaskTimeMode.allDay) {
      if (source.mode == TaskTimeMode.fixed) {
        start = start == null ? null : utcToWall(start, source.timezone);
        end = end == null ? null : utcToWall(end, source.timezone);
      }
      return TaskTime(
        startTime: _dateOnly(start),
        endTime: _dateOnly(end),
        timezone: source.timezone,
        isAllDay: true,
      );
    }
    if (source.mode == TaskTimeMode.allDay) {
      if (source.scheduleKind != TaskScheduleKind.unscheduled &&
          endWallTime == null) {
        throw const TaskTimeDomainException('全天转非全天时必须选择时分');
      }
      start = start == null ? null : startWallTime;
      end = end == null ? null : endWallTime;
    }
    return TaskTime(
      startTime: start == null
          ? null
          : localToUtc(
              start,
              source.timezone,
              preferredUtcOffsetMinutes: startUtcOffsetMinutes,
            ),
      endTime: end == null
          ? null
          : localToUtc(
              end,
              source.timezone,
              preferredUtcOffsetMinutes: endUtcOffsetMinutes,
            ),
      timezone: source.timezone,
    );
  }

  TaskTime changeTimezone(TaskTime source, String timezone) {
    if (!isValidTimezone(timezone)) {
      throw TaskTimeDomainException('无效的 IANA 时区：$timezone');
    }
    return TaskTime(
      startTime: source.startTime,
      endTime: source.endTime,
      timezone: timezone,
      isAllDay: source.isAllDay,
      isFloating: source.isFloating,
    );
  }

  DateTime? reminderBaseUtc(TaskTime time, {int? preferredUtcOffsetMinutes}) {
    final value = time.scheduleKind == TaskScheduleKind.range
        ? time.startTime
        : time.endTime;
    if (value == null) return null;
    if (time.mode == TaskTimeMode.fixed) return value.toUtc();
    return localToUtc(
      value,
      time.timezone,
      preferredUtcOffsetMinutes: preferredUtcOffsetMinutes,
      chooseFirstWhenAmbiguous: true,
    );
  }

  DateTime nextDurationOccurrence(DateTime instant, Duration duration) =>
      instant.toUtc().add(duration);

  DateTime resolveAutomaticOccurrence(DateTime wallTime, String timezone) =>
      localToUtc(
        wallTime,
        timezone,
        chooseFirstWhenAmbiguous: true,
        shiftForwardThroughGap: true,
      );

  static DateTime _wall(DateTime value) => DateTime.utc(
    value.year,
    value.month,
    value.day,
    value.hour,
    value.minute,
    value.second,
    value.millisecond,
    value.microsecond,
  );

  static DateTime? _canonicalWall(DateTime? value) =>
      value == null ? null : _wall(value);

  static DateTime? _dateOnly(DateTime? value) =>
      value == null ? null : DateTime.utc(value.year, value.month, value.day);

  static bool _sameWallTime(DateTime left, DateTime right) =>
      left.year == right.year &&
      left.month == right.month &&
      left.day == right.day &&
      left.hour == right.hour &&
      left.minute == right.minute &&
      left.second == right.second;
}
