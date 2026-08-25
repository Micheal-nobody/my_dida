import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

abstract final class TaskTimezone {
  static const String fallback = 'UTC';

  static bool _initialized = false;

  static void ensureInitialized() {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    _initialized = true;
  }

  static bool isValid(String name) {
    ensureInitialized();
    try {
      tz.getLocation(name);
      return true;
    } on tz.LocationNotFoundException {
      return false;
    }
  }

  static String normalizeOrFallback(String? name) {
    final normalized = name?.trim() ?? '';
    return isValid(normalized) ? normalized : fallback;
  }

  static List<String> get names {
    ensureInitialized();
    return tz.timeZoneDatabase.locations.keys.toList()..sort();
  }
}
