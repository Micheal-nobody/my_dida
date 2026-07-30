import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:provider/provider.dart';

class ChecklistOrganizationDialog extends StatefulWidget {
  const ChecklistOrganizationDialog({super.key});

  @override
  State<ChecklistOrganizationDialog> createState() =>
      _ChecklistOrganizationDialogState();
}

class _ChecklistOrganizationDialogState
    extends State<ChecklistOrganizationDialog> {
  int? _selectedChecklistId;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChecklistProvider>();
    final selectable = provider.configurableChecklists;
    _selectedChecklistId ??= selectable.firstOrNull?.id;
    final selected = provider.physicalChecklists
        .where((item) => item.id == _selectedChecklistId)
        .firstOrNull;
    return AlertDialog(
      title: const Text('组织管理'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionTitle('清单文件夹', () async {
                final name = await _askName('新建文件夹');
                if (name != null) await provider.createFolder(name);
              }),
              for (
                var folderIndex = 0;
                folderIndex < provider.folders.length;
                folderIndex++
              )
                ListTile(
                  leading: IconButton(
                    tooltip: provider.folders[folderIndex].isCollapsed
                        ? '展开'
                        : '折叠',
                    icon: Icon(
                      provider.folders[folderIndex].isCollapsed
                          ? Icons.folder_outlined
                          : Icons.folder_open_outlined,
                    ),
                    onPressed: () =>
                        provider.toggleFolder(provider.folders[folderIndex]),
                  ),
                  title: Text(provider.folders[folderIndex].name),
                  subtitle: Text(
                    '${provider.physicalChecklists.where((item) => item.folderId == provider.folders[folderIndex].id).length} 个清单',
                  ),
                  trailing: Wrap(
                    children: [
                      IconButton(
                        tooltip: '上移',
                        icon: const Icon(Icons.arrow_upward),
                        onPressed: folderIndex == 0
                            ? null
                            : () => provider.moveFolderByOffset(
                                provider.folders[folderIndex],
                                -1,
                              ),
                      ),
                      IconButton(
                        tooltip: '下移',
                        icon: const Icon(Icons.arrow_downward),
                        onPressed: folderIndex == provider.folders.length - 1
                            ? null
                            : () => provider.moveFolderByOffset(
                                provider.folders[folderIndex],
                                1,
                              ),
                      ),
                      IconButton(
                        tooltip: '重命名',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () async {
                          final name = await _askName(
                            '重命名文件夹',
                            provider.folders[folderIndex].name,
                          );
                          if (name != null) {
                            await provider.renameFolder(
                              provider.folders[folderIndex].id,
                              name,
                            );
                          }
                        },
                      ),
                      IconButton(
                        tooltip: '删除',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => provider.deleteFolder(
                          provider.folders[folderIndex].id,
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(),
              const Text('拖动清单调整容器'),
              _containerDropZone(provider, null, '根级', provider.rootChecklists),
              for (final folder in provider.folders)
                _containerDropZone(
                  provider,
                  folder.id,
                  folder.name,
                  provider.checklistsInFolder(folder.id),
                ),
              const Divider(),
              const Text('清单容器与持久化设置'),
              if (selectable.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('请先创建普通清单'),
                )
              else ...[
                DropdownButtonFormField<int>(
                  initialValue: _selectedChecklistId,
                  items: [
                    for (final item in selectable)
                      DropdownMenuItem(value: item.id, child: Text(item.name)),
                  ],
                  onChanged: (value) => setState(() {
                    _selectedChecklistId = value;
                  }),
                ),
                if (selected != null) ...[
                  DropdownButtonFormField<int?>(
                    initialValue: selected.folderId,
                    decoration: const InputDecoration(labelText: '所在文件夹'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('根级')),
                      for (final folder in provider.folders)
                        DropdownMenuItem(
                          value: folder.id,
                          child: Text(folder.name),
                        ),
                    ],
                    onChanged: selected.role == ChecklistRole.inbox
                        ? null
                        : (value) => provider.moveChecklist(selected.id, value),
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('清单顺序')),
                      IconButton(
                        tooltip: '上移',
                        onPressed:
                            selected.role == ChecklistRole.inbox ||
                                provider.checklistPosition(selected) <= 0
                            ? null
                            : () =>
                                  provider.moveChecklistByOffset(selected, -1),
                        icon: const Icon(Icons.arrow_upward),
                      ),
                      IconButton(
                        tooltip: '下移',
                        onPressed:
                            selected.role == ChecklistRole.inbox ||
                                provider.checklistPosition(selected) ==
                                    provider.checklistSiblingCount(selected) - 1
                            ? null
                            : () => provider.moveChecklistByOffset(selected, 1),
                        icon: const Icon(Icons.arrow_downward),
                      ),
                    ],
                  ),
                  DropdownButtonFormField<ChecklistViewMode>(
                    initialValue: selected.viewMode,
                    decoration: const InputDecoration(labelText: '默认视图'),
                    items: const [
                      DropdownMenuItem(
                        value: ChecklistViewMode.list,
                        child: Text('列表'),
                      ),
                      DropdownMenuItem(
                        value: ChecklistViewMode.kanban,
                        child: Text('看板'),
                      ),
                    ],
                    onChanged: (value) => provider.updateChecklistSettings(
                      selected.id,
                      viewMode: value,
                    ),
                  ),
                  DropdownButtonFormField<ChecklistSortMode>(
                    initialValue: selected.sortMode,
                    decoration: const InputDecoration(labelText: '列内排序'),
                    items: [
                      for (final mode in ChecklistSortMode.values)
                        DropdownMenuItem(
                          value: mode,
                          child: Text(_sortModeLabel(mode)),
                        ),
                    ],
                    onChanged: (value) => provider.updateChecklistSettings(
                      selected.id,
                      sortMode: value,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _columns(provider, selected.id),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: provider.canUndoOrganizationChange
              ? provider.undoOrganizationChange
              : null,
          child: const Text('撤销最近变更'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('完成'),
        ),
      ],
    );
  }

  Widget _sectionTitle(String title, VoidCallback onAdd) => Row(
    children: [
      Expanded(child: Text(title)),
      IconButton(
        tooltip: '新建',
        icon: const Icon(Icons.create_new_folder_outlined),
        onPressed: onAdd,
      ),
    ],
  );

  Widget _columns(
    ChecklistProvider provider,
    int checklistId,
  ) => FutureBuilder<List<ChecklistColumn>>(
    future: provider.columnsFor(checklistId),
    builder: (context, snapshot) {
      final columns = snapshot.data ?? const <ChecklistColumn>[];
      return Column(
        children: [
          _sectionTitle('看板列', () async {
            final name = await _askName('新建看板列');
            if (name != null) await provider.createColumn(checklistId, name);
          }),
          if (columns.isEmpty) const Text('尚无实际列，任务将位于“未分组”'),
          for (var index = 0; index < columns.length; index++)
            ListTile(
              title: Text(columns[index].name),
              leading: const Icon(Icons.view_column_outlined),
              trailing: Wrap(
                children: [
                  IconButton(
                    tooltip: '上移',
                    onPressed: index == 0
                        ? null
                        : () => provider.moveColumnByOffset(
                            checklistId,
                            columns,
                            columns[index],
                            -1,
                          ),
                    icon: const Icon(Icons.arrow_upward),
                  ),
                  IconButton(
                    tooltip: '下移',
                    onPressed: index == columns.length - 1
                        ? null
                        : () => provider.moveColumnByOffset(
                            checklistId,
                            columns,
                            columns[index],
                            1,
                          ),
                    icon: const Icon(Icons.arrow_downward),
                  ),
                  IconButton(
                    tooltip: '重命名',
                    onPressed: () async {
                      final name = await _askName(
                        '重命名看板列',
                        columns[index].name,
                      );
                      if (name != null) {
                        await provider.renameColumn(columns[index].id, name);
                      }
                    },
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: '删除',
                    onPressed: () => provider.deleteColumn(columns[index].id),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );

  Widget _containerDropZone(
    ChecklistProvider provider,
    int? folderId,
    String label,
    List<Checklist> checklists,
  ) => DragTarget<Checklist>(
    onWillAcceptWithDetails: (details) =>
        details.data.role != ChecklistRole.inbox &&
        details.data.folderId != folderId,
    onAcceptWithDetails: (details) =>
        provider.moveChecklist(details.data.id, folderId),
    builder: (context, candidates, rejected) => Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(
          color: candidates.isEmpty
              ? Theme.of(context).dividerColor
              : Theme.of(context).colorScheme.primary,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          Wrap(
            spacing: 6,
            children: [
              for (final checklist in checklists)
                LongPressDraggable<Checklist>(
                  data: checklist,
                  feedback: Material(
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(checklist.name),
                    ),
                  ),
                  child: Chip(label: Text(checklist.name)),
                ),
            ],
          ),
        ],
      ),
    ),
  );

  Future<String?> _askName(String title, [String initial = '']) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  String _sortModeLabel(ChecklistSortMode mode) => switch (mode) {
    ChecklistSortMode.custom => '自定义',
    ChecklistSortMode.dueDate => '截止时间',
    ChecklistSortMode.priority => '优先级',
    ChecklistSortMode.title => '标题',
  };
}
