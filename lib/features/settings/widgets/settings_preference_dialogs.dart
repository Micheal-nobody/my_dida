import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';

void showThemeDialog(BuildContext context, SidebarConfigProvider provider) {
  showDialog(
    context: context,
    builder: (context) {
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
                activeColor: Theme.of(context).colorScheme.primary,
                title: const Text('自动'),
                value: AppTheme.system,
              ),
              RadioListTile<AppTheme>(
                activeColor: Theme.of(context).colorScheme.primary,
                title: const Text('浅色'),
                value: AppTheme.light,
              ),
              RadioListTile<AppTheme>(
                activeColor: Theme.of(context).colorScheme.primary,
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
                activeColor: Theme.of(context).colorScheme.primary,
                title: const Text('简体中文'),
                value: AppLanguage.zh,
              ),
              RadioListTile<AppLanguage>(
                activeColor: Theme.of(context).colorScheme.primary,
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
                  activeColor: Theme.of(context).colorScheme.primary,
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
