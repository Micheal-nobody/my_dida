import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/settings/models/sidebar_config.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/task_drawer_sub_section/drawer_checklist_tile.dart';

/// 侧边栏「智能清单」分组
class SmartListSubSection extends StatelessWidget {
  final SidebarConfig config;
  final ChecklistRef currentChecklist;
  final Map<int, int> counts;
  final ValueChanged<ChecklistRef> onChecklistTap;

  const SmartListSubSection({
    super.key,
    required this.config,
    required this.currentChecklist,
    required this.counts,
    required this.onChecklistTap,
  });

  bool _shouldShow(SmartListShowOption option, int count) {
    if (option == SmartListShowOption.hide) return false;
    if (option == SmartListShowOption.show) return true;
    if (option == SmartListShowOption.auto) return count > 0;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final listTiles = <Widget>[];

    // 今天 (id = -1)
    final todayId = AppConstants.todayCheckList.id;
    final todayCount = counts[todayId] ?? 0;
    if (_shouldShow(config.todayShowOption, todayCount)) {
      listTiles.add(
        DrawerStaticChecklistTile(
          icon: Icons.calendar_today_rounded,
          iconColor: Colors.blue,
          title: '今天',
          count: todayCount,
          selected: currentChecklist.isToday,
          onTap: () => onChecklistTap(AppConstants.todayCheckList),
        ),
      );
    }

    // 明天 (id = -2)
    final tomorrowId = AppConstants.tomorrowCheckList.id;
    final tomorrowCount = counts[tomorrowId] ?? 0;
    if (_shouldShow(config.tomorrowShowOption, tomorrowCount)) {
      listTiles.add(
        DrawerStaticChecklistTile(
          icon: Icons.wb_sunny_outlined,
          iconColor: Colors.orange,
          title: '明天',
          count: tomorrowCount,
          selected: currentChecklist.isTomorrow,
          onTap: () => onChecklistTap(AppConstants.tomorrowCheckList),
        ),
      );
    }

    // 最近七天 (id = -3)
    final nextSevenDaysId = AppConstants.nextSevenDaysCheckList.id;
    final nextSevenDaysCount = counts[nextSevenDaysId] ?? 0;
    if (_shouldShow(config.nextSevenDaysShowOption, nextSevenDaysCount)) {
      listTiles.add(
        DrawerStaticChecklistTile(
          icon: Icons.calendar_month_outlined,
          iconColor: Colors.purple,
          title: '最近七天',
          count: nextSevenDaysCount,
          selected: currentChecklist.isNextSevenDays,
          onTap: () => onChecklistTap(AppConstants.nextSevenDaysCheckList),
        ),
      );
    }

    // 所有 (id = -4)
    final allId = AppConstants.allCheckList.id;
    final allCount = counts[allId] ?? 0;
    if (_shouldShow(config.allShowOption, allCount)) {
      listTiles.add(
        DrawerStaticChecklistTile(
          icon: Icons.all_inbox_rounded,
          iconColor: Colors.teal,
          title: '所有',
          count: allCount,
          selected: currentChecklist.isAll,
          onTap: () => onChecklistTap(AppConstants.allCheckList),
        ),
      );
    }

    // 已完成 (id = -5)
    final completedId = AppConstants.completedCheckList.id;
    final completedCount = counts[completedId] ?? 0;
    if (_shouldShow(config.completedShowOption, completedCount)) {
      listTiles.add(
        DrawerStaticChecklistTile(
          icon: Icons.check_circle_outline_rounded,
          iconColor: Colors.green,
          title: '已完成',
          count: completedCount,
          selected: currentChecklist.isCompleted,
          onTap: () => onChecklistTap(AppConstants.completedCheckList),
        ),
      );
    }

    // 垃圾桶 (id = -6)
    final trashId = AppConstants.trashCheckList.id;
    final trashCount = counts[trashId] ?? 0;
    if (_shouldShow(config.trashShowOption, trashCount)) {
      listTiles.add(
        DrawerStaticChecklistTile(
          icon: Icons.delete_outline_rounded,
          iconColor: Theme.of(context).colorScheme.error,
          title: '垃圾桶',
          count: trashCount,
          selected: currentChecklist.isTrash,
          onTap: () => onChecklistTap(AppConstants.trashCheckList),
        ),
      );
    }

    // 四象限
    if (config.showFourQuadrants) {
      listTiles.add(
        DrawerStaticChecklistTile(
          icon: Icons.grid_view_rounded,
          iconColor: Colors.deepPurple,
          title: '四象限',
          count: allCount,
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
}
