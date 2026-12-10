import 'dart:async';

import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:provider/provider.dart';

@immutable
class ChecklistSelection {
  const ChecklistSelection({required this.checklistId, this.columnId});

  final int checklistId;
  final int? columnId;

  @override
  bool operator ==(Object other) =>
      other is ChecklistSelection &&
      checklistId == other.checklistId &&
      columnId == other.columnId;

  @override
  int get hashCode => Object.hash(checklistId, columnId);
}

class ChecklistSelector extends StatelessWidget {
  const ChecklistSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.child,
  });

  final ChecklistSelection? value;
  final FutureOr<void> Function(ChecklistSelection selection) onChanged;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Consumer<ChecklistProvider>(
      builder: (context, provider, _) {
        final currentChecklist = provider.allCheckLists.firstWhere(
          (item) => item.id == value?.checklistId,
          orElse: () => ChecklistRef(
            id: value?.checklistId ?? 1,
            name: '收集箱',
            color: Colors.grey,
          ),
        );

        return PopupMenuButton<void>(
          tooltip: '选择清单',
          constraints: const BoxConstraints(minWidth: 280, maxWidth: 360),
          child:
              child ??
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.folder_open,
                      color: currentChecklist.color,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        currentChecklist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          itemBuilder: (menuContext) => [
            PopupMenuItem<void>(
              padding: EdgeInsets.zero,
              child: _ChecklistTree(
                provider: provider,
                value: value,
                onChanged: (selection) {
                  Navigator.of(menuContext).pop();
                  return onChanged(selection);
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ChecklistTree extends StatefulWidget {
  const _ChecklistTree({
    required this.provider,
    required this.value,
    required this.onChanged,
  });

  final ChecklistProvider provider;
  final ChecklistSelection? value;
  final FutureOr<void> Function(ChecklistSelection selection) onChanged;

  @override
  State<_ChecklistTree> createState() => _ChecklistTreeState();
}

class _ChecklistTreeState extends State<_ChecklistTree> {
  final Set<int> _expandedFolderIds = {};
  final Set<int> _expandedChecklistIds = {};
  late final Future<Map<int, List<ChecklistColumn>>> _columnsFuture;

  @override
  void initState() {
    super.initState();
    _columnsFuture = _loadColumns();
  }

  Future<Map<int, List<ChecklistColumn>>> _loadColumns() async {
    final entries = await Future.wait(
      widget.provider.configurableChecklists.map((checklist) async {
        try {
          final columns = await widget.provider.columnsFor(checklist.id);
          return MapEntry(checklist.id, columns);
        } on Object catch (_) {
          return MapEntry(checklist.id, const <ChecklistColumn>[]);
        }
      }),
    );
    return Map.fromEntries(entries);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<int, List<ChecklistColumn>>>(
      future: _columnsFuture,
      builder: (context, snapshot) {
        final columnsByChecklist = snapshot.data ?? const {};
        return ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.provider.inboxChecklist case final inbox?)
                  _buildChecklist(inbox, columnsByChecklist[inbox.id] ?? []),
                for (final folder in widget.provider.folders)
                  _buildFolder(folder.id, folder.name, columnsByChecklist),
                for (final checklist in widget.provider.rootChecklists)
                  _buildChecklist(
                    checklist,
                    columnsByChecklist[checklist.id] ?? [],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFolder(
    int folderId,
    String name,
    Map<int, List<ChecklistColumn>> columnsByChecklist,
  ) {
    final expanded = _expandedFolderIds.contains(folderId);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _TreeRow(
          key: ValueKey('selector_folder_$folderId'),
          depth: 0,
          icon: expanded ? Icons.folder_open_rounded : Icons.folder_rounded,
          title: name,
          trailing: _expandIcon(expanded),
          onTap: () => setState(() {
            expanded
                ? _expandedFolderIds.remove(folderId)
                : _expandedFolderIds.add(folderId);
          }),
        ),
        if (expanded)
          for (final checklist in widget.provider.checklistsInFolder(folderId))
            _buildChecklist(
              checklist,
              columnsByChecklist[checklist.id] ?? [],
              depth: 1,
            ),
      ],
    );
  }

  Widget _buildChecklist(
    Checklist checklist,
    List<ChecklistColumn> columns, {
    int depth = 0,
  }) {
    final expanded = _expandedChecklistIds.contains(checklist.id);
    final selected =
        widget.value == ChecklistSelection(checklistId: checklist.id);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _TreeRow(
          key: ValueKey('selector_checklist_${checklist.id}'),
          depth: depth,
          icon: checklist.name == '收集箱'
              ? Icons.inbox_rounded
              : Icons.menu_rounded,
          iconColor: Color(checklist.colorValue),
          title: checklist.name,
          selected: selected,
          trailing: columns.isEmpty
              ? null
              : IconButton(
                  key: ValueKey('selector_checklist_expand_${checklist.id}'),
                  visualDensity: VisualDensity.compact,
                  icon: _expandIcon(expanded),
                  onPressed: () => setState(() {
                    expanded
                        ? _expandedChecklistIds.remove(checklist.id)
                        : _expandedChecklistIds.add(checklist.id);
                  }),
                ),
          onTap: () =>
              widget.onChanged(ChecklistSelection(checklistId: checklist.id)),
        ),
        if (expanded)
          for (final column in columns)
            _TreeRow(
              key: ValueKey('selector_column_${column.id}'),
              depth: depth + 1,
              icon: Icons.view_column_outlined,
              iconColor: Color(checklist.colorValue),
              title: column.name,
              selected:
                  widget.value ==
                  ChecklistSelection(
                    checklistId: checklist.id,
                    columnId: column.id,
                  ),
              onTap: () => widget.onChanged(
                ChecklistSelection(
                  checklistId: checklist.id,
                  columnId: column.id,
                ),
              ),
            ),
      ],
    );
  }

  Widget _expandIcon(bool expanded) => AnimatedRotation(
    turns: expanded ? 0.25 : 0,
    duration: const Duration(milliseconds: 200),
    child: const Icon(Icons.chevron_right_rounded, size: 20),
  );
}

class _TreeRow extends StatelessWidget {
  const _TreeRow({
    super.key,
    required this.depth,
    required this.icon,
    required this.title,
    required this.onTap,
    this.iconColor,
    this.trailing,
    this.selected = false,
  });

  final int depth;
  final IconData icon;
  final Color? iconColor;
  final String title;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = iconColor ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Material(
      color: selected ? color.withValues(alpha: 0.12) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: EdgeInsets.only(left: 12 + depth * 24, right: 4),
            child: Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? color : null,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
