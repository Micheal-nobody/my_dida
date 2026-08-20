import 'package:my_dida/core/config/app_config.dart';

class TestConfig implements AppConfig {
  @override
  String get dbName => 'mydida_test_pre4';

  @override
  List<String> get obsoleteDbNames => const ['mydida_test_pre3'];
}
