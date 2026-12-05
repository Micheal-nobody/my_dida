import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/checklist/widgets/add_checklist_dialog.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/task_drawer_sub_section/drawer_checklist_tile.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/drawer_folder_section.dart';
import 'package:provider/provider.dart';

/// 侧边栏「自定义清单」分组（含文件夹与右键菜单）
class CustomListSubSection extends StatefulWidget {
  final ChecklistProvider provider;
  final Map<int, int> counts;
  final ChecklistVO currentChecklist;
  final ValueChanged<ChecklistVO> onChecklistTap;

  const CustomListSubSection({
    super.key,
    required this.provider,
    required this.counts,
    required this.currentChecklist,
    required this.onChecklistTap,
  });

  @override
  State<CustomListSubSection> createState() => _CustomListSubSectionState();
}

class _CustomListSubSectionState extends State<CustomListSubSection> {
  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (provider.configurableChecklists.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Dimensions.paddingM),
            child: Text(
              '暂无自定义清单',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 14,
              ),
            ),
          ),

        for (final folder in provider.folders)
          DrawerFolderSection(
            folder: folder,
            checklists: provider.checklistsInFolder(folder.id),
            provider: provider,
            counts: widget.counts,
            currentChecklist: widget.currentChecklist,
            onChecklistTap: widget.onChecklistTap,
            onChecklistLongPress: _showChecklistContextMenu,
          ),
        for (final entity in provider.rootChecklists)
          DrawerCustomChecklistTile(
            checklist: provider.convertToVO(entity),
            count: widget.counts[entity.id] ?? 0,
            selected: widget.currentChecklist.id == entity.id,
            onTap: () => widget.onChecklistTap(provider.convertToVO(entity)),
            onLongPress: (tapPosition) => _showChecklistContextMenu(
              provider.convertToVO(entity),
              tapPosition,
            ),
          ),
      ],
    );
  }

  void _showChecklistContextMenu(ChecklistVO checklist, Offset tapPosition) {
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        tapPosition.dx,
        tapPosition.dy,
        tapPosition.dx,
        tapPosition.dy,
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
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(width: Dimensions.paddingS),
              Text(
                UIStrings.delete,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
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
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text(UIStrings.delete),
          ),
        ],
      ),
    );
  }
}
