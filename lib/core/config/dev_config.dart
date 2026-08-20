import 'package:my_dida/core/config/app_config.dart';

class DevConfig implements AppConfig {
  @override
  String get dbName => 'mydida_dev_pre4';

  @override
  List<String> get obsoleteDbNames => const ['mydida_dev_pre3'];
}
