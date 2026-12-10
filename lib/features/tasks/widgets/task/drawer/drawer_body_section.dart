import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/task_drawer_sub_section/drawer_checklist_tile.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/task_drawer_sub_section/drawer_tags_sub_section.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/task_drawer_sub_section/custom_list_sub_section.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/task_drawer_sub_section/smart_list_sub_section.dart';
import 'package:provider/provider.dart';

class DrawerBodySection extends StatefulWidget {
  const DrawerBodySection({super.key});

  @override
  State<DrawerBodySection> createState() => _DrawerBodySectionState();
}

class _DrawerBodySectionState extends State<DrawerBodySection> {
  final AppMessageService _messageService = getIt<AppMessageService>();

  @override
  Widget build(BuildContext context) {
    final configProvider = Provider.of<SidebarConfigProvider>(context);
    final checklistProvider = Provider.of<ChecklistProvider>(context);
    final taskProvider = Provider.of<TaskProvider>(context, listen: false);
    final config = configProvider.config;
    final currentChecklist = checklistProvider.currentCheckList;

    final customListIds = checklistProvider.configurableChecklists
        .map((item) => item.id)
        .toList();

    return FutureBuilder<Map<int, int>>(
      future: _loadCounts(taskProvider, checklistProvider),
      builder: (context, snapshot) {
        final counts = snapshot.data ?? const <int, int>{};

        return ListView(
          children: [
            // 智能清单模块
            if (config.showSmartLists) ...[
              SmartListSubSection(
                config: config,
                currentChecklist: currentChecklist,
                counts: counts,
                onChecklistTap: _switchChecklist,
              ),
            ],

            // 收集箱清单
            if (checklistProvider.inboxChecklist case final inbox?) ...[
              DrawerStaticChecklistTile(
                icon: Icons.inbox_rounded,
                iconColor: Colors.deepOrange,
                title: inbox.name,
                count: counts[inbox.id] ?? 0,
                selected: currentChecklist.isInbox,
                onTap: () =>
                    _switchChecklist(checklistProvider.convertToVO(inbox)),
              ),
              _buildDivider(),
            ],

            // 标签模块
            if (config.showTags) ...[
              const DrawerTagsSection(),
              _buildDivider(),
            ],

            // 自定义清单模块
            if (config.showCustomLists) ...[
              FutureBuilder<Map<int, int>>(
                future: taskProvider.getTaskCountsByChecklistIds(customListIds),
                builder: (context, customSnapshot) {
                  return CustomListSubSection(
                    provider: checklistProvider,
                    counts: customSnapshot.data ?? const <int, int>{},
                    currentChecklist: currentChecklist,
                    onChecklistTap: _switchChecklist,
                  );
                },
              ),
              _buildDivider(),
            ],

            // 过滤器模块
            if (config.showFilters) ...[
              _buildFiltersGroup(context),
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: Dimensions.paddingM,
                ),
                child: Divider(
                  height: 1,
                  thickness: Dimensions.borderThin,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Padding _buildDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Dimensions.paddingS),
      child: Divider(
        height: 1,
        thickness: Dimensions.borderThin,
        color: Theme.of(context).colorScheme.outlineVariant,
      ),
    );
  }

  Future<Map<int, int>> _loadCounts(
    TaskProvider taskProvider,
    ChecklistProvider checklistProvider,
  ) async {
    final counts = await taskProvider.getSmartListCounts();
    final inbox = checklistProvider.inboxChecklist;
    if (inbox != null) {
      final inboxCounts = await taskProvider.getTaskCountsByChecklistIds([
        inbox.id,
      ]);
      counts[inbox.id] = inboxCounts[inbox.id] ?? 0;
    }
    return counts;
  }

  // Filters placeholder
  Widget _buildFiltersGroup(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: Dimensions.paddingM),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Dimensions.paddingS,
            ),
            child: Text(
              '过滤器',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => _showPlaceholderSnackBar('过滤器开发中'),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(Dimensions.paddingS),
              child: Icon(
                Icons.add_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: Dimensions.iconS,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _switchChecklist(ChecklistVO checklist) {
    Provider.of<ChecklistProvider>(
      context,
      listen: false,
    ).updateCurChecklist(checklist);
    Navigator.of(context).pop();
  }

  void _showPlaceholderSnackBar(String message) {
    _messageService.showInfo(message);
  }
}
