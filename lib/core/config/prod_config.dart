import 'package:my_dida/core/config/app_config.dart';

class ProdConfig implements AppConfig {
  @override
  String get dbName => 'mydida_prod_pre3';

  @override
  List<String> get obsoleteDbNames => const ['mydida_prod_pre2'];
}
