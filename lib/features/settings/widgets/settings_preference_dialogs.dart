import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/themes/theme_provider.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';

void showThemeDialog(BuildContext context, SidebarConfigProvider provider) {
  showDialog(
    context: context,
    builder: (context) {
      final colorTheme = context.theme;
      return AlertDialog(
        title: const Text('主题设置'),
        content: RadioGroup<AppTheme>(
          groupValue: provider.config.theme,
          onChanged: (val) {
            if (val != null) provider.updateTheme(val);
            context.pop();
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<AppTheme>(
                activeColor: colorTheme.selectedColor,
                title: const Text('自动'),
                value: AppTheme.system,
              ),
              RadioListTile<AppTheme>(
                activeColor: colorTheme.selectedColor,
                title: const Text('浅色'),
                value: AppTheme.light,
              ),
              RadioListTile<AppTheme>(
                activeColor: colorTheme.selectedColor,
                title: const Text('深色'),
                value: AppTheme.dark,
              ),
            ],
          ),
        ),
      );
    },
  );
}

void showLanguageDialog(BuildContext context, SidebarConfigProvider provider) {
  showDialog(
    context: context,
    builder: (context) {
      final colorTheme = context.theme;
      return AlertDialog(
        title: const Text('语言设置'),
        content: RadioGroup<AppLanguage>(
          groupValue: provider.config.language,
          onChanged: (val) {
            if (val != null) provider.updateLanguage(val);
            context.pop();
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<AppLanguage>(
                activeColor: colorTheme.selectedColor,
                title: const Text('简体中文'),
                value: AppLanguage.zh,
              ),
              RadioListTile<AppLanguage>(
                activeColor: colorTheme.selectedColor,
                title: const Text('English'),
                value: AppLanguage.en,
              ),
            ],
          ),
        ),
      );
    },
  );
}

void showDefaultChecklistDialog(
  BuildContext context,
  SidebarConfigProvider configProvider,
  ChecklistProvider checklistProvider,
) {
  showDialog(
    context: context,
    builder: (context) {
      final colorTheme = context.theme;
      return AlertDialog(
        title: const Text('选择默认清单'),
        content: SizedBox(
          width: double.maxFinite,
          child: RadioGroup<int>(
            groupValue: configProvider.config.defaultChecklistId,
            onChanged: (val) {
              if (val != null) {
                configProvider.updateDefaultChecklistId(val);
              }
              context.pop();
            },
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: checklistProvider.allCheckLists.length,
              itemBuilder: (context, index) {
                final list = checklistProvider.allCheckLists[index];
                return RadioListTile<int>(
                  activeColor: colorTheme.selectedColor,
                  title: Text(list.name),
                  value: list.id,
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

Future<void> showTaskTimezoneDialog(
  BuildContext context,
  SidebarConfigProvider provider,
) async {
  final domain = TaskTimeDomain();
  var query = '';
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final filtered = domain.timezoneNames
            .where((name) => name.toLowerCase().contains(query.toLowerCase()))
            .toList();
        return AlertDialog(
          title: const Text('日期与时间'),
          content: SizedBox(
            width: double.maxFinite,
            height: 480,
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('浮动时间'),
                  subtitle: const Text('开启后，任务时间不随所在时区变化'),
                  value: provider.config.useFloatingTaskTime,
                  onChanged: (value) async {
                    final confirmed = await _confirmTaskTimeChange(
                      dialogContext,
                      title: value ? '开启浮动时间？' : '关闭浮动时间？',
                      message: '此操作会转换全部任务（包括已完成和回收站任务）的时间。',
                    );
                    if (!confirmed) return;
                    await provider.updateUseFloatingTaskTime(value);
                    setState(() {});
                  },
                ),
                const Divider(),
                RadioListTile<DefaultTaskTimezoneMode>(
                  title: const Text('跟随设备'),
                  subtitle: const Text('使用当前设备时区，适用于所有任务'),
                  value: DefaultTaskTimezoneMode.followDevice,
                  groupValue: provider.config.defaultTaskTimezoneMode,
                  onChanged: (value) async {
                    if (value == null) return;
                    final confirmed = await _confirmTaskTimeChange(
                      dialogContext,
                      title: '更改任务时区？',
                      message: '全部任务将改用当前设备时区；已有固定任务的真实时刻不会改变。',
                    );
                    if (!confirmed) return;
                    await provider.updateDefaultTaskTimezone(mode: value);
                    setState(() {});
                  },
                ),
                TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: '搜索 IANA 时区',
                  ),
                  onChanged: (value) => setState(() => query = value),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final timezone = filtered[index];
                      final selected =
                          provider.config.defaultTaskTimezoneMode ==
                              DefaultTaskTimezoneMode.fixed &&
                          provider.config.fixedTaskTimezone == timezone;
                      return RadioListTile<String>(
                        title: Text(timezone),
                        subtitle: Text(
                          _formatUtcOffset(
                            domain.timezoneOffsetAt(timezone, DateTime.now()),
                          ),
                        ),
                        value: timezone,
                        groupValue: selected
                            ? provider.config.fixedTaskTimezone
                            : null,
                        onChanged: (value) async {
                          if (value == null) return;
                          final confirmed = await _confirmTaskTimeChange(
                            dialogContext,
                            title: '更改任务时区？',
                            message: '全部任务将改用 $value；已有固定任务的真实时刻不会改变。',
                          );
                          if (!confirmed) return;
                          await provider.updateDefaultTaskTimezone(
                            mode: DefaultTaskTimezoneMode.fixed,
                            fixedTimezone: value,
                          );
                          setState(() {});
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('完成'),
            ),
          ],
        );
      },
    ),
  );
}

Future<bool> _confirmTaskTimeChange(
  BuildContext context, {
  required String title,
  required String message,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确认转换'),
          ),
        ],
      ),
    ) ??
    false;

String _formatUtcOffset(Duration offset) {
  final sign = offset.isNegative ? '-' : '+';
  final minutes = offset.inMinutes.abs();
  return 'UTC$sign${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
}
