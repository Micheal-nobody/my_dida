import 'package:my_dida/core/config/app_config.dart';

class ProdConfig implements AppConfig {
  @override
  String get envName => 'PROD';

  @override
  String get apiBaseUrl => 'https://api.mydida.com';

  @override
  bool get enableLogging => false;

  @override
  bool get enablePerformanceMonitor => false;

  @override
  String get dbName => 'mydida_prod_pre3';

  @override
  List<String> get obsoleteDbNames => const ['mydida_prod_pre2'];
}
