import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/themes/color_themes.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';

class DrawerFolderSection extends StatefulWidget {
  final ChecklistFolder folder;
  final List<Checklist> checklists;
  final ChecklistProvider provider;
  final Map<int, int> counts;
  final ChecklistVO currentChecklist;
  final ColorTheme colorTheme;
  final ValueChanged<ChecklistVO> onChecklistTap;
  final void Function(ChecklistVO, Offset) onChecklistLongPress;

  const DrawerFolderSection({
    super.key,
    required this.folder,
    required this.checklists,
    required this.provider,
    required this.counts,
    required this.currentChecklist,
    required this.colorTheme,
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
  Offset _tapPosition = Offset.zero;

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
          padding: const EdgeInsets.only(top: Dimensions.paddingS),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(Dimensions.radiusL),
              onTap: _toggleFolder,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: Dimensions.paddingS,
                  vertical: Dimensions.paddingS,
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
                          color: widget.colorTheme.textSecondary,
                          size: Dimensions.iconS,
                        ),
                      ),
                    ),
                    const SizedBox(width: Dimensions.paddingS),
                    Expanded(
                      child: Text(
                        widget.folder.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: widget.colorTheme.textPrimary,
                        ),
                      ),
                    ),
                    RotationTransition(
                      turns: _iconTurns,
                      child: Icon(
                        Icons.chevron_right_rounded,
                        color: widget.colorTheme.textSecondary,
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
                _buildCustomChecklistTile(
                  checklist: widget.provider.convertToVO(entity),
                  count: widget.counts[entity.id] ?? 0,
                  selected: widget.currentChecklist.id == entity.id,
                  onTap: () => widget.onChecklistTap(
                    widget.provider.convertToVO(entity),
                  ),
                  colorTheme: widget.colorTheme,
                  isNested: true,
                ),
            ],
          ),
        ),
      ],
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
          onLongPress: () =>
              widget.onChecklistLongPress(checklist, _tapPosition),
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
}
