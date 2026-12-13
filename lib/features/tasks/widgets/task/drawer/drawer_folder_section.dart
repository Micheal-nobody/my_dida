import 'dart:async';

import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/sidebar_drag_data.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/task_drawer_sub_section/drawer_checklist_tile.dart';

class DrawerFolderSection extends StatefulWidget {
  final ChecklistFolder folder;
  final List<Checklist> checklists;
  final ChecklistProvider provider;
  final Map<int, int> counts;
  final ChecklistRef currentChecklist;
  final ValueChanged<ChecklistRef> onChecklistTap;
  final void Function(ChecklistRef, Offset) onChecklistLongPress;
  final void Function(int checklistId, int folderId) onChecklistDropIntoFolder;
  final void Function(Offset globalOffset)? onDragMove;
  final void Function(Offset startPosition)? onDragStarted;
  final VoidCallback? onDragEnded;

  const DrawerFolderSection({
    super.key,
    required this.folder,
    required this.checklists,
    required this.provider,
    required this.counts,
    required this.currentChecklist,
    required this.onChecklistTap,
    required this.onChecklistLongPress,
    required this.onChecklistDropIntoFolder,
    this.onDragMove,
    this.onDragStarted,
    this.onDragEnded,
  });

  @override
  State<DrawerFolderSection> createState() => _DrawerFolderSectionState();
}

class _DrawerFolderSectionState extends State<DrawerFolderSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _heightFactor;
  late final Animation<double> _iconTurns;
  bool _isCollapsed = true;
  Offset _tapPosition = Offset.zero;
  Offset _grabOffset = Offset.zero;
  SidebarDragData? _lastDropData;

  @override
  void initState() {
    super.initState();
    _isCollapsed = widget.folder.isCollapsed;
    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _heightFactor = _controller.drive(CurveTween(curve: Curves.fastOutSlowIn));
    _iconTurns = _controller.drive(Tween<double>(begin: 0.0, end: 0.25));
    if (!_isCollapsed) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant DrawerFolderSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.folder.isCollapsed != oldWidget.folder.isCollapsed) {
      _isCollapsed = widget.folder.isCollapsed;
      if (_isCollapsed) {
        _controller.reverse();
      } else {
        _controller.forward();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleFolder() {
    setState(() {
      _isCollapsed = !_isCollapsed;
      if (_isCollapsed) {
        _controller.reverse();
      } else {
        _controller.forward();
      }
    });
    widget.provider.toggleFolder(widget.folder, notify: false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          key: ValueKey('folder_${widget.folder.id}'),
          padding: const EdgeInsets.only(top: Dimensions.paddingXS),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return DragTarget<SidebarDragData>(
                onWillAcceptWithDetails: (details) =>
                    details.data is SidebarChecklistDragData,
                onAcceptWithDetails: (details) {
                  final data = details.data;
                  if (data is SidebarChecklistDragData &&
                      data.originFolderId != widget.folder.id) {
                    widget.onChecklistDropIntoFolder(
                      data.checklist.id,
                      widget.folder.id,
                    );
                  }
                },
                builder: (context, candidates, rejected) {
                  final highlighted = candidates.any(
                    (data) =>
                        data is SidebarChecklistDragData &&
                        data.originFolderId != widget.folder.id,
                  );
                  final content = Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Dimensions.radiusL),
                      onTap: _toggleFolder,
                      onTapDown: (details) {
                        _tapPosition = details.globalPosition;
                        final box = context.findRenderObject();
                        if (box is RenderBox && box.hasSize) {
                          _grabOffset = box.globalToLocal(
                            details.globalPosition,
                          );
                        }
                      },
                      child: _buildHeaderRow(context, highlighted: highlighted),
                    ),
                  );
                  return LongPressDraggable<SidebarDragData>(
                    data: SidebarFolderDragData(widget.folder),
                    delay: kSidebarDragDelay,
                    dragAnchorStrategy: pointerDragAnchorStrategy,
                    feedback: Transform.translate(
                      offset: -_grabOffset,
                      child: Material(
                        elevation: 6,
                        color: Colors.transparent,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            top: Dimensions.paddingXS,
                          ),
                          child: SizedBox(
                            width: constraints.maxWidth,
                            child: _buildHeaderRow(context, highlighted: false),
                          ),
                        ),
                      ),
                    ),
                    childWhenDragging: Opacity(opacity: 0.35, child: content),
                    onDragStarted: () =>
                        widget.onDragStarted?.call(_tapPosition),
                    onDragEnd: (details) => widget.onDragEnded?.call(),
                    child: content,
                  );
                },
              );
            },
          ),
        ),
        SizeTransition(
          sizeFactor: _heightFactor,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < widget.checklists.length; index++)
                _FolderOrderTarget(
                  index: index,
                  onDragMove: widget.onDragMove,
                  onDropAt: (insertionIndex) {
                    final data = _lastDropData;
                    _lastDropData = null;
                    if (data == null) return;
                    final orderedIds = widget.checklists
                        .map((item) => item.id)
                        .toList();
                    if (data is SidebarChecklistDragData) {
                      final fromId = data.checklist.id;
                      final currentIndex = orderedIds.indexOf(fromId);
                      final target = insertionIndex > currentIndex
                          ? insertionIndex - 1
                          : insertionIndex;
                      if (currentIndex < 0 || currentIndex == target) return;
                      orderedIds
                        ..removeAt(currentIndex)
                        ..insert(target.clamp(0, orderedIds.length), fromId);
                      unawaited(
                        widget.provider.reorderChecklists(
                          widget.folder.id,
                          orderedIds,
                        ),
                      );
                    }
                  },
                  onWillAccept: (details) =>
                      details.data is SidebarChecklistDragData &&
                      (details.data as SidebarChecklistDragData)
                              .originFolderId ==
                          widget.folder.id,
                  onAccepted: (data) => _lastDropData = data,
                  child: DrawerCustomChecklistTile(
                    checklist: ChecklistRef.fromEntity(
                      widget.checklists[index],
                    ),
                    count: widget.counts[widget.checklists[index].id] ?? 0,
                    selected:
                        widget.currentChecklist.id ==
                        widget.checklists[index].id,
                    isNested: true,
                    folderId: widget.folder.id,
                    onTap: () => widget.onChecklistTap(
                      ChecklistRef.fromEntity(widget.checklists[index]),
                    ),
                    onLongPress: (tapPosition) => widget.onChecklistLongPress(
                      ChecklistRef.fromEntity(widget.checklists[index]),
                      tapPosition,
                    ),
                    onDragStarted: widget.onDragStarted,
                    onDragEnded: widget.onDragEnded,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeaderRow(BuildContext context, {required bool highlighted}) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Dimensions.paddingS,
        vertical: Dimensions.paddingXS,
      ),
      decoration: BoxDecoration(
        color: highlighted
            ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)
            : null,
        borderRadius: BorderRadius.circular(Dimensions.radiusL),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            height: 32,
            child: Center(
              child: Icon(
                _isCollapsed ? Icons.folder_rounded : Icons.folder_open_rounded,
                color: highlighted
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                size: Dimensions.iconS,
              ),
            ),
          ),
          const SizedBox(width: Dimensions.paddingXS),
          Expanded(
            child: Text(
              widget.folder.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: highlighted
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          RotationTransition(
            turns: _iconTurns,
            child: Icon(
              Icons.chevron_right_rounded,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: Dimensions.iconS,
            ),
          ),
        ],
      ),
    );
  }
}

/// 文件夹内部清单的投放目标：根据指针在条目的上半区或下半区决定插入位置。
class _FolderOrderTarget extends StatefulWidget {
  final int index;
  final Widget child;
  final bool Function(DragTargetDetails<SidebarDragData> details) onWillAccept;
  final void Function(SidebarDragData data) onAccepted;
  final void Function(int insertionIndex) onDropAt;
  final void Function(Offset globalOffset)? onDragMove;

  const _FolderOrderTarget({
    required this.index,
    required this.child,
    required this.onWillAccept,
    required this.onAccepted,
    required this.onDropAt,
    this.onDragMove,
  });

  @override
  State<_FolderOrderTarget> createState() => _FolderOrderTargetState();
}

class _FolderOrderTargetState extends State<_FolderOrderTarget> {
  final GlobalKey _childKey = GlobalKey();
  bool _before = true;

  @override
  Widget build(BuildContext context) {
    return DragTarget<SidebarDragData>(
      onWillAcceptWithDetails: widget.onWillAccept,
      onMove: (details) {
        final box = _childKey.currentContext?.findRenderObject() as RenderBox?;
        if (box != null && box.hasSize) {
          final local = box.globalToLocal(details.offset);
          final before = local.dy < box.size.height / 2;
          if (before != _before && mounted) {
            setState(() => _before = before);
          }
        }
        widget.onDragMove?.call(details.offset);
      },
      onAcceptWithDetails: (details) {
        widget.onAccepted(details.data);
        widget.onDropAt(widget.index + (_before ? 0 : 1));
      },
      onLeave: (_) {
        if (_before && mounted) {
          // no state change needed, will clear when next onMove fires
        }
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
