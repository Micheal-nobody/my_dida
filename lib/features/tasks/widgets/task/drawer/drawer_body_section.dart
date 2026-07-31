import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/themes/color_themes.dart';
import 'package:my_dida/core/themes/theme_provider.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/checklist/widgets/add_checklist_dialog.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/drawer_folder_section.dart';
import 'package:provider/provider.dart';

class DrawerBodySection extends StatefulWidget {
  const DrawerBodySection({super.key});

  @override
  State<DrawerBodySection> createState() => _DrawerBodySectionState();
}

class _DrawerBodySectionState extends State<DrawerBodySection> {
  final AppMessageService _messageService = getIt<AppMessageService>();
  Offset _tapPosition = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final configProvider = Provider.of<SidebarConfigProvider>(context);
    final checklistProvider = Provider.of<ChecklistProvider>(context);
    final taskProvider = Provider.of<TaskProvider>(context, listen: false);
    final config = configProvider.config;
    final currentChecklist = checklistProvider.currentCheckList;

    final physicalChecklists = checklistProvider.configurableChecklists;

    return FutureBuilder<Map<int, int>>(
      future: taskProvider.getSmartListCounts(),
      builder: (context, snapshot) {
        final counts = snapshot.data ?? const <int, int>{};

        final customListIds = physicalChecklists
            .map((item) => item.id)
            .toList();
        return FutureBuilder<Map<int, int>>(
          future: taskProvider.getTaskCountsByChecklistIds(customListIds),
          builder: (context, customSnapshot) {
            final colorTheme = context.theme;

            final customCounts = customSnapshot.data ?? const <int, int>{};

            return ListView(
              children: [
                // 智能清单模块
                if (config.showSmartLists) ...[
                  _buildSmartListsGroup(
                    context,
                    config,
                    currentChecklist,
                    counts,
                  ),
                ],

                // 入件箱清单
                if (checklistProvider.inboxChecklist case final inbox?)
                  _buildStaticChecklistTile(
                    icon: Icons.inbox_rounded,
                    iconColor: Colors.deepOrange,
                    title: inbox.name,
                    count: counts[inbox.id] ?? 0,
                    selected: currentChecklist.isInbox,
                    onTap: () =>
                        _switchChecklist(checklistProvider.convertToVO(inbox)),
                  ),

                // 标签模块
                if (config.showTags) ...[
                  DrawerTagsSection(config: config, colorTheme: colorTheme),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: Dimensions.paddingM,
                    ),
                    child: Divider(
                      height: 1,
                      thickness: Dimensions.borderThin,
                      color: colorTheme.border,
                    ),
                  ),
                ],

                // 自定义清单模块
                if (config.showCustomLists) ...[
                  _buildCustomListsGroup(
                    context,
                    checklistProvider,
                    customCounts,
                    currentChecklist,
                  ),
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
                      color: colorTheme.border,
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  bool _shouldShowSmartList(int id, SmartListShowOption option, int count) {
    if (option == SmartListShowOption.hide) return false; // Hide
    if (option == SmartListShowOption.show) return true; // Show
    if (option == SmartListShowOption.auto) return count > 0; // Auto
    return false;
  }

  // Built-in Smart Lists visibility groups
  Widget _buildSmartListsGroup(
    BuildContext context,
    dynamic config,
    ChecklistVO currentChecklist,
    Map<int, int> counts,
  ) {
    final List<Widget> listTiles = [];

    // 今天 (id = -1)
    final todayId = AppConstants.todayCheckList.id;
    final todayCount = counts[todayId] ?? 0;
    if (_shouldShowSmartList(todayId, config.todayShowOption, todayCount)) {
      listTiles.add(
        _buildStaticChecklistTile(
          icon: Icons.calendar_today_rounded,
          iconColor: Colors.blue,
          title: '今天',
          count: todayCount,
          selected: currentChecklist.isToday,
          onTap: () => _switchChecklist(AppConstants.todayCheckList),
        ),
      );
    }

    // 明天 (id = -2)
    final tomorrowId = AppConstants.tomorrowCheckList.id;
    final tomorrowCount = counts[tomorrowId] ?? 0;
    if (_shouldShowSmartList(
      tomorrowId,
      config.tomorrowShowOption,
      tomorrowCount,
    )) {
      listTiles.add(
        _buildStaticChecklistTile(
          icon: Icons.wb_sunny_outlined,
          iconColor: Colors.orange,
          title: '明天',
          count: tomorrowCount,
          selected: currentChecklist.isTomorrow,
          onTap: () => _switchChecklist(AppConstants.tomorrowCheckList),
        ),
      );
    }

    // 最近七天 (id = -3)
    final nextSevenDaysId = AppConstants.nextSevenDaysCheckList.id;
    final nextSevenDaysCount = counts[nextSevenDaysId] ?? 0;
    if (_shouldShowSmartList(
      nextSevenDaysId,
      config.nextSevenDaysShowOption,
      nextSevenDaysCount,
    )) {
      listTiles.add(
        _buildStaticChecklistTile(
          icon: Icons.calendar_month_outlined,
          iconColor: Colors.purple,
          title: '最近七天',
          count: nextSevenDaysCount,
          selected: currentChecklist.isNextSevenDays,
          onTap: () => _switchChecklist(AppConstants.nextSevenDaysCheckList),
        ),
      );
    }

    // 所有 (id = -4)
    final allId = AppConstants.allCheckList.id;
    final allCount = counts[allId] ?? 0;
    if (_shouldShowSmartList(allId, config.allShowOption, allCount)) {
      listTiles.add(
        _buildStaticChecklistTile(
          icon: Icons.all_inbox_rounded,
          iconColor: Colors.teal,
          title: '所有',
          count: allCount,
          selected: currentChecklist.isAll,
          onTap: () => _switchChecklist(AppConstants.allCheckList),
        ),
      );
    }

    // 已完成 (id = -5)
    final completedId = AppConstants.completedCheckList.id;
    final completedCount = counts[completedId] ?? 0;
    if (_shouldShowSmartList(
      completedId,
      config.completedShowOption,
      completedCount,
    )) {
      listTiles.add(
        _buildStaticChecklistTile(
          icon: Icons.check_circle_outline_rounded,
          iconColor: Colors.green,
          title: '已完成',
          count: completedCount,
          selected: currentChecklist.isCompleted,
          onTap: () => _switchChecklist(AppConstants.completedCheckList),
        ),
      );
    }

    // 垃圾桶 (id = -6)
    final trashId = AppConstants.trashCheckList.id;
    final trashCount = counts[trashId] ?? 0;
    if (_shouldShowSmartList(trashId, config.trashShowOption, trashCount)) {
      listTiles.add(
        _buildStaticChecklistTile(
          icon: Icons.delete_outline_rounded,
          iconColor: Colors.red,
          title: '垃圾桶',
          count: trashCount,
          selected: currentChecklist.isTrash,
          onTap: () => _switchChecklist(AppConstants.trashCheckList),
        ),
      );
    }

    // 四象限
    if (config.showFourQuadrants == true) {
      final fourQuadrantsCount = counts[allId] ?? 0;
      listTiles.add(
        _buildStaticChecklistTile(
          icon: Icons.grid_view_rounded,
          iconColor: Colors.deepPurple,
          title: '四象限',
          count: fourQuadrantsCount,
          selected: false,
          onTap: () {
            Navigator.of(context).pop();
            context.push('/four_quadrants');
          },
        ),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: listTiles);
  }

  // Custom User Lists
  Widget _buildCustomListsGroup(
    BuildContext context,
    ChecklistProvider provider,
    Map<int, int> counts,
    ChecklistVO currentChecklist,
  ) {
    final colorTheme = context.theme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (provider.configurableChecklists.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Dimensions.paddingM),
            child: Text(
              '暂无自定义清单',
              textAlign: TextAlign.center,
              style: TextStyle(color: colorTheme.textSecondary, fontSize: 14),
            ),
          ),

        for (final folder in provider.folders)
          DrawerFolderSection(
            folder: folder,
            checklists: provider.checklistsInFolder(folder.id),
            provider: provider,
            counts: counts,
            currentChecklist: currentChecklist,
            colorTheme: colorTheme,
            onChecklistTap: _switchChecklist,
            onChecklistLongPress: (checklist, tapPosition) {
              _tapPosition = tapPosition;
              _showChecklistContextMenu(checklist, colorTheme);
            },
          ),
        for (final entity in provider.rootChecklists)
          _buildCustomChecklistTile(
            checklist: provider.convertToVO(entity),
            count: counts[entity.id] ?? 0,
            selected: currentChecklist.id == entity.id,
            onTap: () => _switchChecklist(provider.convertToVO(entity)),
            colorTheme: colorTheme,
          ),
      ],
    );
  }

  // Filters placeholder
  Widget _buildFiltersGroup(BuildContext context) {
    final colorTheme = context.theme;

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
                color: colorTheme.textSecondary,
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
                color: colorTheme.textSecondary,
                size: Dimensions.iconS,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStaticChecklistTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required int count,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final colorTheme = context.theme;

    return Padding(
      key: ValueKey('smart_list_$title'),
      padding: const EdgeInsets.only(top: Dimensions.paddingS),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Dimensions.radiusL),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: Dimensions.paddingS,
              vertical: Dimensions.paddingS,
            ),
            decoration: BoxDecoration(
              color: selected ? iconColor.withValues(alpha: 0.12) : null,
              borderRadius: BorderRadius.circular(Dimensions.radiusL),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  height: 32,
                  child: Center(
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(Dimensions.radiusM),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        icon,
                        size: Dimensions.iconS,
                        color: iconColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: Dimensions.paddingS),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                      color: selected ? iconColor : colorTheme.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 14,
                    color: selected ? iconColor : colorTheme.textSecondary,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCustomChecklistTile({
    required ChecklistVO checklist,
    required int count,
    required bool selected,
    required VoidCallback onTap,
    required ColorTheme colorTheme,
    bool isNested = false,
  }) {
    final leftPadding = Dimensions.paddingS + (isNested ? 24.0 : 0.0);

    return Padding(
      key: ValueKey('custom_list_${checklist.id}'),
      padding: const EdgeInsets.only(top: Dimensions.paddingS),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Dimensions.radiusL),
          onTap: onTap,
          onTapDown: (details) {
            _tapPosition = details.globalPosition;
          },
          onLongPress: () => _showChecklistContextMenu(checklist, colorTheme),
          child: Container(
            padding: EdgeInsets.only(
              left: leftPadding,
              right: Dimensions.paddingS,
              top: Dimensions.paddingS,
              bottom: Dimensions.paddingS,
            ),
            decoration: BoxDecoration(
              color: selected ? checklist.color.withValues(alpha: 0.12) : null,
              borderRadius: BorderRadius.circular(Dimensions.radiusL),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  height: 32,
                  child: Center(
                    child: Icon(
                      Icons.menu_rounded,
                      color: checklist.color,
                      size: Dimensions.iconS,
                    ),
                  ),
                ),
                const SizedBox(width: Dimensions.paddingS),
                Expanded(
                  child: Text(
                    checklist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                      color: selected
                          ? checklist.color
                          : colorTheme.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 14,
                    color: selected
                        ? checklist.color
                        : colorTheme.textSecondary,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showChecklistContextMenu(ChecklistVO checklist, ColorTheme colorTheme) {
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        _tapPosition.dx,
        _tapPosition.dy,
        _tapPosition.dx,
        _tapPosition.dy,
      ),
      items: [
        const PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit, size: Dimensions.iconS),
              SizedBox(width: Dimensions.paddingS),
              Text(UIStrings.edit),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(
                Icons.delete,
                size: Dimensions.iconS,
                color: colorTheme.error,
              ),
              const SizedBox(width: Dimensions.paddingS),
              Text(UIStrings.delete, style: TextStyle(color: colorTheme.error)),
            ],
          ),
        ),
      ],
    ).then((value) {
      if (value != null && mounted) {
        _handleChecklistAction(value, checklist);
      }
    });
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

  void _handleChecklistAction(String action, ChecklistVO checklist) {
    switch (action) {
      case 'edit':
        _showEditChecklistDialog(checklist);
        break;
      case 'delete':
        _showDeleteChecklistDialog(checklist);
        break;
    }
  }

  void _showEditChecklistDialog(ChecklistVO checklist) {
    showDialog(
      context: context,
      builder: (context) => AddChecklistDialog(checklist: checklist),
    );
  }

  void _showDeleteChecklistDialog(ChecklistVO checklist) {
    final colorTheme = context.theme;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(UIStrings.deleteChecklistTitle),
        content: Text('你确定要删除 "${checklist.name}" ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(UIStrings.cancel),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(context).pop();
              final provider = Provider.of<ChecklistProvider>(
                context,
                listen: false,
              );
              await provider.deleteChecklist(checklist);
            },
            style: ElevatedButton.styleFrom(backgroundColor: colorTheme.error),
            child: const Text(UIStrings.delete),
          ),
        ],
      ),
    );
  }
}

class DrawerTagsSection extends StatefulWidget {
  final dynamic config;
  final ColorTheme colorTheme;

  const DrawerTagsSection({
    super.key,
    required this.config,
    required this.colorTheme,
  });

  @override
  State<DrawerTagsSection> createState() => _DrawerTagsSectionState();
}

class _DrawerTagsSectionState extends State<DrawerTagsSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _heightFactor;
  late final Animation<double> _iconTurns;
  bool _isExpanded = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _heightFactor = _controller.drive(CurveTween(curve: Curves.fastOutSlowIn));
    _iconTurns = _controller.drive(Tween<double>(begin: 0.0, end: 0.25));
    if (_isExpanded) {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleTags() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final taskProvider = Provider.of<TaskProvider>(context, listen: false);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: Dimensions.paddingM),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Dimensions.paddingS,
                ),
                child: Text(
                  '标签',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: widget.colorTheme.textSecondary,
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _toggleTags,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.all(Dimensions.paddingS),
                  child: RotationTransition(
                    turns: _iconTurns,
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: widget.colorTheme.textSecondary,
                      size: Dimensions.iconS,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizeTransition(
          sizeFactor: _heightFactor,
          child: FutureBuilder<List<String>>(
            future: taskProvider.getGlobalTags(),
            builder: (context, snapshot) {
              final tags = snapshot.data ?? const [];
              if (tags.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Dimensions.paddingS,
                    vertical: Dimensions.paddingS,
                  ),
                  child: Text(
                    '暂无标签',
                    style: TextStyle(
                      fontSize: 14,
                      color: widget.colorTheme.textSecondary,
                    ),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Dimensions.paddingS,
                  vertical: Dimensions.paddingS,
                ),
                child: Wrap(
                  spacing: Dimensions.paddingS,
                  runSpacing: Dimensions.paddingS,
                  children: tags
                      .map(
                        (tag) => ActionChip(
                          label: Text(tag),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            color: widget.colorTheme.textPrimary,
                          ),
                          padding: EdgeInsets.zero,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('已选择标签: $tag')),
                            );
                          },
                        ),
                      )
                      .toList(),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
