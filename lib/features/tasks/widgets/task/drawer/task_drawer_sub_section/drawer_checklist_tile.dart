import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/sidebar_drag_data.dart';

/// 智能清单、入件箱等固定清单的侧边栏条目
class DrawerStaticChecklistTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const DrawerStaticChecklistTile({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: ValueKey('smart_list_$title'),
      padding: const EdgeInsets.only(top: Dimensions.paddingXS),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Dimensions.radiusL),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: Dimensions.paddingS,
              vertical: Dimensions.paddingXS,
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
                      color: selected
                          ? iconColor
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 14,
                    color: selected
                        ? iconColor
                        : Theme.of(context).colorScheme.onSurfaceVariant,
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
}

/// 自定义清单（含文件夹内嵌套）的侧边栏条目
class DrawerCustomChecklistTile extends StatefulWidget {
  final ChecklistRef checklist;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final void Function(Offset position)? onLongPress;
  final bool isNested;

  /// 所在文件夹 id，root 层为 null。
  final int? folderId;
  final void Function(Offset startPosition)? onDragStarted;
  final VoidCallback? onDragEnded;

  const DrawerCustomChecklistTile({
    super.key,
    required this.checklist,
    required this.count,
    required this.selected,
    required this.onTap,
    this.onLongPress,
    this.isNested = false,
    this.folderId,
    this.onDragStarted,
    this.onDragEnded,
  });

  @override
  State<DrawerCustomChecklistTile> createState() =>
      _DrawerCustomChecklistTileState();
}

class _DrawerCustomChecklistTileState extends State<DrawerCustomChecklistTile> {
  Offset _tapPosition = Offset.zero;
  Offset _grabOffset = Offset.zero;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: ValueKey('custom_list_${widget.checklist.id}'),
      padding: const EdgeInsets.only(top: Dimensions.paddingXS),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return LongPressDraggable<SidebarDragData>(
            data: SidebarChecklistDragData(
              checklist: widget.checklist,
              originFolderId: widget.folderId,
            ),
            delay: kSidebarDragDelay,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: Transform.translate(
              offset: -_grabOffset,
              child: Material(
                elevation: 6,
                color: Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.only(top: Dimensions.paddingXS),
                  child: SizedBox(
                    width: constraints.maxWidth,
                    child: _buildContent(context),
                  ),
                ),
              ),
            ),
            childWhenDragging: Opacity(
              opacity: 0.35,
              child: _buildContent(context),
            ),
            onDragStarted: () => widget.onDragStarted?.call(_tapPosition),
            onDragEnd: (details) {
              widget.onDragEnded?.call();
              final moved =
                  (details.offset - _tapPosition).distance >=
                  kSidebarMenuMoveThreshold;
              if (!moved) widget.onLongPress?.call(_tapPosition);
            },
            child: _buildContent(context),
          );
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final checklist = widget.checklist;
    final selected = widget.selected;
    final leftPadding = Dimensions.paddingS + (widget.isNested ? 30.0 : 0.0);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(Dimensions.radiusL),
        onTap: widget.onTap,
        onTapDown: (details) {
          _tapPosition = details.globalPosition;
          final box = context.findRenderObject();
          if (box is RenderBox && box.hasSize) {
            _grabOffset = box.globalToLocal(details.globalPosition);
          }
        },
        child: Container(
          padding: EdgeInsets.only(
            left: leftPadding,
            right: Dimensions.paddingS,
            top: Dimensions.paddingXS,
            bottom: Dimensions.paddingXS,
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
              const SizedBox(width: Dimensions.paddingXS),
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
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              Text(
                '${widget.count}',
                style: TextStyle(
                  fontSize: 14,
                  color: selected
                      ? checklist.color
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
