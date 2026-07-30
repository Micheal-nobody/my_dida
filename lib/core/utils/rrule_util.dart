import 'package:my_dida/features/tasks/models/repeat_pattern.dart';

class RRuleUtil {
  // Cache for memorizing RRule calculations
  static final Map<String, List<DateTime>> _rruleCache = {};
  static const int _maxCacheSize = 100;

  // Clear cache when it gets too large
  static void _clearCacheIfNeeded() {
    if (_rruleCache.length > _maxCacheSize) {
      _rruleCache.clear();
    }
  }

  // Generate cache key for memoization
  static String _generateCacheKey(
    DateTime startTime,
    String rrule,
    int count,
  ) => '${startTime.millisecondsSinceEpoch}_${rrule}_$count';

  /// Generate next [count] occurrence dates starting from [startTime]
  /// according to the given iCal RRULE string (supports common fields).
  ///
  /// Supported:
  /// - FREQ: DAILY, WEEKLY, MONTHLY, YEARLY
  /// - INTERVAL
  /// - BYDAY (for WEEKLY) e.g. MO,TU
  /// - BYMONTHDAY (for MONTHLY/YEARLY)
  /// - BYMONTH (for YEARLY)
  static List<DateTime> nextOccurrences(
    DateTime startTime,
    String rrule,
    int count,
  ) {
    final pattern = RepeatPattern.parse(rrule);
    if (pattern.isNone) return const [];

    final cacheKey = _generateCacheKey(startTime, rrule, count);
    if (_rruleCache.containsKey(cacheKey)) {
      return _rruleCache[cacheKey]!;
    }
    _clearCacheIfNeeded();

    if (pattern.isEbbinghaus) {
      final results = <DateTime>[];
      final normalizedStart = DateTime(
        startTime.year,
        startTime.month,
        startTime.day,
      );
      const offsets = [1, 2, 4, 7, 15, 30];
      for (final offset in offsets) {
        results.add(normalizedStart.add(Duration(days: offset)));
        if (results.length >= count) break;
      }
      _rruleCache[cacheKey] = results;
      return results;
    }

    if (pattern.isWorkday) {
      final results = <DateTime>[];
      DateTime cursor = DateTime(
        startTime.year,
        startTime.month,
        startTime.day,
      );
      while (results.length < count) {
        if (cursor.weekday >= 1 && cursor.weekday <= 5) {
          results.add(cursor);
        }
        cursor = cursor.add(const Duration(days: 1));
      }
      _rruleCache[cacheKey] = results;
      return results;
    }

    final List<DateTime> results = [];
    DateTime cursor = startTime;

    bool addIfSameDay(DateTime d) {
      final normalized = DateTime(d.year, d.month, d.day);
      if (results.isEmpty || !results.last.isAtSameMomentAs(normalized)) {
        results.add(normalized);
      }
      return results.length >= count;
    }

    switch (pattern.type) {
      case RepeatType.minutely:
        while (results.length < count) {
          results.add(cursor);
          cursor = cursor.add(Duration(minutes: pattern.interval));
        }
        break;
      case RepeatType.hourly:
        while (results.length < count) {
          results.add(cursor);
          cursor = cursor.add(Duration(hours: pattern.interval));
        }
        break;
      case RepeatType.daily:
        while (results.length < count) {
          if (addIfSameDay(cursor)) break;
          cursor = cursor.add(Duration(days: pattern.interval));
        }
        break;
      case RepeatType.weekly:
        // If weekdays is specified, use it; otherwise fallback to the weekday of startTime
        final List<int> weekdays = pattern.weekdays.isNotEmpty
            ? pattern.weekdays
            : [startTime.weekday];
        // Sort weekdays for stable order Mon..Sun
        weekdays.sort();

        // Start from the week of startTime
        DateTime weekAnchor = _startOfWeek(cursor);
        while (results.length < count) {
          for (final w in weekdays) {
            final candidate = weekAnchor.add(Duration(days: w - 1));
            if (!candidate.isBefore(startTime)) {
              if (addIfSameDay(candidate)) break;
            }
          }
          if (results.length >= count) break;
          weekAnchor = weekAnchor.add(Duration(days: 7 * pattern.interval));
        }
        break;
      case RepeatType.monthly:
        // Use dayOfMonth if provided, otherwise the day of startTime
        final int dom = pattern.dayOfMonth ?? startTime.day;
        DateTime monthCursor = DateTime(cursor.year, cursor.month, dom);
        // If the first candidate is before startTime, move forward
        if (monthCursor.isBefore(startTime)) {
          monthCursor = DateTime(
            cursor.year,
            cursor.month + pattern.interval,
            dom,
          );
        }
        while (results.length < count) {
          // Handle overflow days (e.g., Feb 30) by clamping to last day of month
          final clamped = _safeDate(monthCursor.year, monthCursor.month, dom);
          if (!clamped.isBefore(startTime)) {
            if (addIfSameDay(clamped)) break;
          }
          monthCursor = DateTime(
            monthCursor.year,
            monthCursor.month + pattern.interval,
            dom,
          );
        }
        break;
      case RepeatType.yearly:
        final int m = pattern.month ?? startTime.month;
        final int domY = pattern.dayOfMonth ?? startTime.day;
        DateTime yearCursor = DateTime(cursor.year, m, domY);
        if (yearCursor.isBefore(startTime)) {
          yearCursor = DateTime(cursor.year + pattern.interval, m, domY);
        }
        while (results.length < count) {
          final clamped = _safeDate(yearCursor.year, m, domY);
          if (!clamped.isBefore(startTime)) {
            if (addIfSameDay(clamped)) break;
          }
          yearCursor = DateTime(yearCursor.year + pattern.interval, m, domY);
        }
        break;
      default:
        return const [];
    }

    // Cache the results before returning
    _rruleCache[cacheKey] = results;
    return results;
  }

  // Optimized method for getting occurrences within a specific date range
  static List<DateTime> getOccurrencesInRange(
    DateTime startTime,
    String rrule,
    DateTime rangeStart,
    DateTime rangeEnd,
  ) {
    final pattern = RepeatPattern.parse(rrule);
    if (pattern.isNone) return const [];

    // Generate more occurrences than needed, then filter
    // This is more efficient than generating all possible occurrences
    final maxOccurrences = _calculateMaxOccurrencesNeeded(
      rangeStart,
      rangeEnd,
      pattern,
    );
    final allOccurrences = nextOccurrences(startTime, rrule, maxOccurrences);

    return allOccurrences
        .where((date) => !date.isBefore(rangeStart) && !date.isAfter(rangeEnd))
        .toList();
  }

  // Calculate reasonable maximum occurrences needed for a date range
  static int _calculateMaxOccurrencesNeeded(
    DateTime rangeStart,
    DateTime rangeEnd,
    RepeatPattern pattern,
  ) {
    final daysDifference = rangeEnd.difference(rangeStart).inDays;

    switch (pattern.type) {
      case RepeatType.minutely:
        return rangeEnd.difference(rangeStart).inMinutes + 2;
      case RepeatType.hourly:
        return rangeEnd.difference(rangeStart).inHours + 2;
      case RepeatType.daily:
        return daysDifference + 1;
      case RepeatType.weekly:
        return (daysDifference / 7).ceil() * 7 + 7; // Add buffer
      case RepeatType.monthly:
        return (daysDifference / 30).ceil() + 2; // Add buffer
      case RepeatType.yearly:
        return (daysDifference / 365).ceil() + 1;
      default:
        return daysDifference + 1; // Default fallback
    }
  }

  // Clear cache manually if needed
  static void clearCache() {
    _rruleCache.clear();
  }

  static String optionKeyFromSelection(String selection) {
    final v = selection;
    if (!v.startsWith('RRULE:')) return v; // 已是中文标签，例如“无”
    if (v.contains('FREQ=MINUTELY')) return '每分钟';
    if (v.contains('FREQ=HOURLY')) return '每小时';
    if (v.contains('FREQ=DAILY')) return '每天';
    if (v.contains('FREQ=WEEKLY') && v.contains('BYDAY=MO,TU,WE,TH,FR')) {
      return '每周工作日 (周一至周五)';
    }
    if (v.contains('FREQ=WEEKLY')) return '每周（选择星期）';
    if (v.contains('FREQ=MONTHLY')) return '每月（选择日）';
    if (v.contains('FREQ=YEARLY')) return '每年（选择月日）';
    return '自定义（频率与间隔）';
  }

  static String humanize(String rrule) =>
      RepeatPattern.parse(rrule).toReadableString(null);

  // Get the Monday of the week for the given date
  static DateTime _startOfWeek(DateTime date) {
    final int diff = date.weekday - DateTime.monday; // 0 for Monday
    return DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(Duration(days: diff));
  }

  // Safely create a date; if day exceeds last day of month, clamp it
  static DateTime _safeDate(int year, int month, int day) {
    final int lastDay = DateTime(year, month + 1, 0).day;
    final int clamped = day > lastDay ? lastDay : (day < 1 ? 1 : day);
    return DateTime(year, month, clamped);
  }
}
