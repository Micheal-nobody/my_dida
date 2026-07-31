import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/drawer_body_section.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/drawer_footer_section.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/drawer_header_section.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/drawer_search_section.dart';
import 'package:provider/provider.dart';

class TodoDrawer extends StatelessWidget {
  const TodoDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final configProvider = Provider.of<SidebarConfigProvider>(context);
    final config = configProvider.config;

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            // 1. 用户信息区 (Profile Section)
            if (config.showProfile) const DrawerHeaderSection(),

            // 2. 搜索区 (Search Section)
            if (config.showSearch) const DrawerSearchSection(),

            // 3. 侧边栏主体内容 (Body Section)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: Dimensions.paddingM,
                ),
                child: const DrawerBodySection(),
              ),
            ),

            // 4. 底部固定工具栏 (Bottom Toolbar Section)
            const DrawerFooterSection(),
          ],
        ),
      ),
    );
  }
}
