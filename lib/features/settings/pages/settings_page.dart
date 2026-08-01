import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/checklist/widgets/checklist_organization_dialog.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/settings/widgets/data_management_dialogs.dart';
import 'package:my_dida/features/settings/widgets/data_management_settings_section.dart';
import 'package:my_dida/features/settings/widgets/settings_preference_dialogs.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final configProvider = Provider.of<SidebarConfigProvider>(context);
    final checklistProvider = Provider.of<ChecklistProvider>(context);
    final config = configProvider.config;

    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        children: [
          // 个人中心 Section
          const SectionHeader('个人中心'),
          Card(
            margin: const EdgeInsets.symmetric(
              horizontal: Dimensions.paddingM,
              vertical: Dimensions.paddingXS,
            ),
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Dimensions.radiusL),
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.grey.shade200,
                child: Icon(
                  Icons.person,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              title: const Text(
                'Michel-nobody',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text('2201389816@qq.com'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                // Placeholder
              },
            ),
          ),

          // 偏好设置 Section
          const SectionHeader('偏好设置'),
          Card(
            margin: const EdgeInsets.symmetric(
              horizontal: Dimensions.paddingM,
              vertical: Dimensions.paddingXS,
            ),
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Dimensions.radiusL),
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('主题'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        config.theme == AppTheme.light
                            ? '浅色'
                            : config.theme == AppTheme.dark
                            ? '深色'
                            : '自动',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => showThemeDialog(context, configProvider),
                ),
                Divider(
                  height: 1,
                  indent: 50,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                ListTile(
                  leading: const Icon(Icons.menu_open),
                  title: const Text('侧边栏'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/settings/sidebar'),
                ),
                Divider(
                  height: 1,
                  indent: 50,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                ListTile(
                  leading: const Icon(Icons.volume_up_outlined),
                  title: const Text('声音与振动'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('声音与振动设置开发中')));
                  },
                ),
                Divider(
                  height: 1,
                  indent: 50,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                ListTile(
                  leading: const Icon(Icons.language),
                  title: const Text('语言'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        config.language == AppLanguage.zh ? '简体中文' : 'English',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => showLanguageDialog(context, configProvider),
                ),
              ],
            ),
          ),

          // 任务管理 Section
          const SectionHeader('任务管理'),
          Card(
            margin: const EdgeInsets.symmetric(
              horizontal: Dimensions.paddingM,
              vertical: Dimensions.paddingXS,
            ),
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Dimensions.radiusL),
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('智能清单'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/settings/smart-lists'),
                ),
                Divider(
                  height: 1,
                  indent: 50,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                ListTile(
                  leading: const Icon(Icons.tune_rounded),
                  title: const Text('管理清单组织'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (_) => ChangeNotifierProvider.value(
                      value: checklistProvider,
                      child: const ChecklistOrganizationDialog(),
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 50,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                ListTile(
                  leading: const Icon(Icons.inbox_outlined),
                  title: const Text('默认清单'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        checklistProvider.allCheckLists
                            .firstWhere(
                              (c) => c.id == config.defaultChecklistId,
                              orElse: () =>
                                  checklistProvider.allCheckLists.first,
                            )
                            .name,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => showDefaultChecklistDialog(
                    context,
                    configProvider,
                    checklistProvider,
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 50,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                ListTile(
                  leading: const Icon(Icons.access_time),
                  title: const Text('日期与时间'),
                  subtitle: Text(
                    config.defaultTaskTimezoneMode ==
                            DefaultTaskTimezoneMode.followDevice
                        ? '任务时区：跟随设备 · ${config.useFloatingTaskTime ? '浮动时间' : '固定时间'}'
                        : '任务时区：${config.fixedTaskTimezone} · ${config.useFloatingTaskTime ? '浮动时间' : '固定时间'}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showTaskTimezoneDialog(context, configProvider),
                ),
              ],
            ),
          ),

          // 备份与同步 Section
          const SectionHeader('备份与同步'),
          DataManagementSettingsSection(
            borderColor: Theme.of(context).colorScheme.outlineVariant,
            onImport: () => showImportDialog(context, checklistProvider),
            onExport: () => showExportDialog(context),
            onDelete: () => showDeleteDialog(context, checklistProvider),
          ),

          // 关于 Section
          const SectionHeader('关于'),
          Card(
            margin: const EdgeInsets.symmetric(
              horizontal: Dimensions.paddingM,
              vertical: Dimensions.paddingXS,
            ),
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Dimensions.radiusL),
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('版本信息'),
                  subtitle: const Text('v1.1.0'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    launchUrl(
                      Uri.parse(
                        'https://github.com/Micheal-nobody/my_dida/releases',
                      ),
                      mode: LaunchMode.externalApplication,
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: Dimensions.paddingL),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: Dimensions.paddingL,
        top: Dimensions.paddingM,
        bottom: Dimensions.paddingS,
      ),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
