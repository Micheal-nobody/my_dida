abstract class AppConfig {
  String get envName;

  String get apiBaseUrl;

  bool get enableLogging;

  bool get enablePerformanceMonitor;

  String get dbName;

  List<String> get obsoleteDbNames;
}
