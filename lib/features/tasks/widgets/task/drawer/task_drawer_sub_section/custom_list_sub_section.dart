import 'dart:async';

import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/features/checklist/models/checklist_root_order.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/checklist/widgets/add_checklist_dialog.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/drawer_folder_section.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/sidebar_drag_data.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/task_drawer_sub_section/drawer_checklist_tile.dart';
import 'package:provider/provider.dart';

/// 侧边栏「自定义清单」分组（含文件夹与右键菜单）。
///
/// 文件夹与根级清单共用 [ChecklistProvider.rootEntries] 的顺序，支持长按拖动
/// 交错排序，清单也可拖入文件夹或从文件夹拖回 root。
class CustomListSubSection extends StatefulWidget {
  final ChecklistProvider provider;
  final Map<int, int> counts;
  final ChecklistRef currentChecklist;
  final ValueChanged<ChecklistRef> onChecklistTap;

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
  Offset? _dragStart;
  Timer? _autoScrollTimer;
  int _autoScrollDirection = 0;

  @override
  void dispose() {
    _stopAutoScroll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    final entries = provider.rootEntries;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (entries.isEmpty)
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
        for (var index = 0; index < entries.length; index++)
          _buildEntry(context, entries[index], index),
      ],
    );
  }

  Widget _buildEntry(BuildContext context, RootEntry entry, int index) {
    final provider = widget.provider;

    switch (entry.kind) {
      case RootEntryKind.folder:
        final folder = provider.folderById(entry.id);
        if (folder == null) return const SizedBox.shrink();
        return _RootOrderTarget(
          index: index,
          onDragMove: _handleDragMove,
          onDrop: _handleRootDrop,
          child: DrawerFolderSection(
            folder: folder,
            checklists: provider.checklistsInFolder(folder.id),
            provider: provider,
            counts: widget.counts,
            currentChecklist: widget.currentChecklist,
            onChecklistTap: widget.onChecklistTap,
            onChecklistLongPress: _showChecklistContextMenu,
            onChecklistDropIntoFolder: _moveChecklistIntoFolder,
            onDragMove: _handleDragMove,
            onDragStarted: (startPosition) => _dragStart = startPosition,
            onDragEnded: _handleDragEnded,
          ),
        );
      case RootEntryKind.checklist:
        final entity = provider.rootChecklistById(entry.id);
        if (entity == null) return const SizedBox.shrink();
        final checklist = ChecklistRef.fromEntity(entity);
        return _RootOrderTarget(
          index: index,
          onDragMove: _handleDragMove,
          onDrop: _handleRootDrop,
          child: DrawerCustomChecklistTile(
            checklist: checklist,
            count: widget.counts[entity.id] ?? 0,
            selected: widget.currentChecklist.id == entity.id,
            onTap: () => widget.onChecklistTap(checklist),
            onLongPress: (tapPosition) =>
                _showChecklistContextMenu(checklist, tapPosition),
            onDragStarted: (startPosition) => _dragStart = startPosition,
            onDragEnded: _handleDragEnded,
          ),
        );
    }
  }

  void _handleDragEnded() {
    _dragStart = null;
    _stopAutoScroll();
  }

  void _handleRootDrop(
    SidebarDragData data,
    int insertionIndex,
    Offset dropOffset,
  ) {
    final start = _dragStart;
    if (start != null &&
        (dropOffset - start).distance < kSidebarMenuMoveThreshold) {
      // 长按后原地松手：由条目自身弹出菜单，不执行排序。
      return;
    }

    switch (data) {
      case SidebarChecklistDragData(:final checklist, :final originFolderId):
        if (originFolderId == null) {
          _reorderRootEntry(RootEntry.checklist(checklist.id), insertionIndex);
        } else {
          unawaited(
            widget.provider.moveChecklistToRootAt(
              checklist.id,
              insertionIndex.clamp(0, widget.provider.rootEntries.length),
            ),
          );
        }
      case SidebarFolderDragData(:final folder):
        _reorderRootEntry(RootEntry.folder(folder.id), insertionIndex);
    }
  }

  void _reorderRootEntry(RootEntry dragged, int insertionIndex) {
    final entries = widget.provider.rootEntries;
    final from = entries.indexOf(dragged);
    if (from < 0) return;
    final target = insertionIndex > from ? insertionIndex - 1 : insertionIndex;
    if (target == from) return;
    final next = [...entries]..removeAt(from);
    next.insert(target.clamp(0, next.length), dragged);
    unawaited(widget.provider.reorderRootEntries(next));
  }

  void _moveChecklistIntoFolder(int checklistId, int folderId) {
    unawaited(widget.provider.moveChecklistToFolder(checklistId, folderId));
  }

  /// 拖到侧边栏上下边缘时自动滚动。
  void _handleDragMove(Offset globalOffset) {
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null) return;
    final box = scrollable.context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;

    const edge = 56.0;
    final top = box.localToGlobal(Offset.zero).dy;
    final bottom = top + box.size.height;
    var direction = 0;
    if (globalOffset.dy < top + edge) {
      direction = -1;
    } else if (globalOffset.dy > bottom - edge) {
      direction = 1;
    }

    if (direction == 0) {
      _stopAutoScroll();
      return;
    }
    if (_autoScrollTimer != null && _autoScrollDirection == direction) return;

    _stopAutoScroll();
    _autoScrollDirection = direction;
    final position = scrollable.position;
    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!position.hasContentDimensions) return;
      final next = (position.pixels + direction * 8).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (next == position.pixels) {
        _stopAutoScroll();
        return;
      }
      position.jumpTo(next);
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    _autoScrollDirection = 0;
  }

  void _showChecklistContextMenu(ChecklistRef checklist, Offset tapPosition) {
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
              Text('编辑'),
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
                '删除',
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

  void _handleChecklistAction(String action, ChecklistRef checklist) {
    switch (action) {
      case 'edit':
        _showEditChecklistDialog(checklist);
        break;
      case 'delete':
        _showDeleteChecklistDialog(checklist);
        break;
    }
  }

  void _showEditChecklistDialog(ChecklistRef checklist) {
    showDialog(
      context: context,
      builder: (context) => AddChecklistDialog(checklist: checklist),
    );
  }

  void _showDeleteChecklistDialog(ChecklistRef checklist) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除收纳箱?'),
        content: Text('你确定要删除 "${checklist.name}" ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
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
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}

/// root 层条目的投放目标：根据指针位于条目上半区或下半区决定插入位置，
/// 并以 primary 色线段提示目标位置。
class _RootOrderTarget extends StatefulWidget {
  final int index;
  final Widget child;
  final void Function(Offset globalOffset) onDragMove;
  final void Function(
    SidebarDragData data,
    int insertionIndex,
    Offset dropOffset,
  )
  onDrop;

  const _RootOrderTarget({
    required this.index,
    required this.child,
    required this.onDragMove,
    required this.onDrop,
  });

  @override
  State<_RootOrderTarget> createState() => _RootOrderTargetState();
}

class _RootOrderTargetState extends State<_RootOrderTarget> {
  final GlobalKey _childKey = GlobalKey();
  bool _before = true;

  @override
  Widget build(BuildContext context) {
    return DragTarget<SidebarDragData>(
      onWillAcceptWithDetails: (details) => true,
      onMove: (details) {
        final box = _childKey.currentContext?.findRenderObject() as RenderBox?;
        if (box != null && box.hasSize) {
          final local = box.globalToLocal(details.offset);
          final before = local.dy < box.size.height / 2;
          if (before != _before && mounted) {
            setState(() => _before = before);
          }
        }
        widget.onDragMove(details.offset);
      },
      onAcceptWithDetails: (details) {
        widget.onDrop(
          details.data,
          widget.index + (_before ? 0 : 1),
          details.offset,
        );
      },
      builder: (context, candidates, rejected) {
        final active = candidates.isNotEmpty;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildIndicator(active && _before),
            KeyedSubtree(key: _childKey, child: widget.child),
            _buildIndicator(active && !_before),
          ],
        );
      },
    );
  }

  Widget _buildIndicator(bool visible) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      height: 2,
      color: visible
          ? Theme.of(context).colorScheme.primary
          : Colors.transparent,
    );
  }
}
