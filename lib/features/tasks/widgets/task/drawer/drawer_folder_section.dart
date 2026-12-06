import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/widgets/task/drawer/task_drawer_sub_section/drawer_checklist_tile.dart';

class DrawerFolderSection extends StatefulWidget {
  final ChecklistFolder folder;
  final List<Checklist> checklists;
  final ChecklistProvider provider;
  final Map<int, int> counts;
  final ChecklistVO currentChecklist;
  final ValueChanged<ChecklistVO> onChecklistTap;
  final void Function(ChecklistVO, Offset) onChecklistLongPress;

  const DrawerFolderSection({
    super.key,
    required this.folder,
    required this.checklists,
    required this.provider,
    required this.counts,
    required this.currentChecklist,
    required this.onChecklistTap,
    required this.onChecklistLongPress,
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
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(Dimensions.radiusL),
              onTap: _toggleFolder,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: Dimensions.paddingS,
                  vertical: Dimensions.paddingXS,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: Center(
                        child: Icon(
                          _isCollapsed
                              ? Icons.folder_rounded
                              : Icons.folder_open_rounded,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                          color: Theme.of(context).colorScheme.onSurface,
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
              ),
            ),
          ),
        ),
        SizeTransition(
          sizeFactor: _heightFactor,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final entity in widget.checklists)
                DrawerCustomChecklistTile(
                  checklist: widget.provider.convertToVO(entity),
                  count: widget.counts[entity.id] ?? 0,
                  selected: widget.currentChecklist.id == entity.id,
                  isNested: true,
                  onTap: () => widget.onChecklistTap(
                    widget.provider.convertToVO(entity),
                  ),
                  onLongPress: (tapPosition) => widget.onChecklistLongPress(
                    widget.provider.convertToVO(entity),
                    tapPosition,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
