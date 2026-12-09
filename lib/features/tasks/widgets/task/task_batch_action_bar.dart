import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_batch_service.dart';
import 'package:my_dida/features/tasks/services/task_markdown_exporter.dart';
import 'package:my_dida/features/tasks/widgets/selectors/checklist_selector.dart';
import 'package:my_dida/features/tasks/widgets/selectors/task_priority_selector.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/tag_picker_dialog.dart';
import 'package:my_dida/shared/widgets/dialog_utils.dart';
import 'package:provider/provider.dart';

class TaskBatchActionBar extends StatelessWidget {
  const TaskBatchActionBar({required this.orderedTasks, super.key});

  final List<Task> orderedTasks;

  @override
  Widget build(BuildContext context) {
    final pageProvider = Provider.of<TaskPageProvider>(context);
    final isTrash = pageProvider.currentChecklist.isTrash;
    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _BatchAction(
                  icon: Icons.event_outlined,
                  label: '日期',
                  onTap: () => _changeDate(context),
                ),
                SizedBox(
                  width: 68,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TaskPrioritySelector(
                        value: TaskPriority.none,
                        onChanged: (priority) =>
                            _changePriority(context, priority),
                      ),
                      const SizedBox(height: 4),
                      const Text('优先级', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                _BatchAction(
                  icon: Icons.label_outline,
                  label: '标签',
                  onTap: () => _replaceTags(context),
                ),
                ChecklistSelector(
                  value: null,
                  onChanged: (selection) =>
                      _moveToChecklist(context, selection),
                  child: const _BatchActionContent(
                    icon: Icons.folder_open_outlined,
                    label: 'Checklist',
                  ),
                ),
                _BatchAction(
                  icon: Icons.file_download_outlined,
                  label: '导出',
                  onTap: () => _exportMarkdown(context),
                ),
                _BatchAction(
                  icon: isTrash ? Icons.delete_forever : Icons.delete_outline,
                  label: isTrash ? '永久删除' : '删除',
                  color: Theme.of(context).colorScheme.error,
                  onTap: () => _delete(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Task> _selectedTasks(BuildContext context) =>
      Provider.of<TaskPageProvider>(
        context,
        listen: false,
      ).selectedTasksIn(orderedTasks);

  Future<void> _changeDate(BuildContext context) async {
    final tasks = _selectedTasks(context);
    if (tasks.isEmpty) return;
    final now = DateTime.now();
    final initialDate = tasks.first.startTime ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (date == null || !context.mounted) return;
    await _run(
      context,
      successMessage: (count) => '已更新 $count 项任务的日期',
      operation: (service, tasks) => service.changeDate(tasks, date),
    );
  }

  Future<void> _changePriority(BuildContext context, TaskPriority priority) =>
      _run(
        context,
        successMessage: (count) => '已更新 $count 项任务的优先级',
        operation: (service, tasks) => service.setPriority(tasks, priority),
      );

  Future<void> _replaceTags(BuildContext context) async {
    final pageProvider = Provider.of<TaskPageProvider>(context, listen: false);
    final tags = await TagPickerDialog.show(
      context,
      initialTags: const [],
      allTags: pageProvider.allTags,
      title: '统一替换所选任务标签',
    );
    if (tags == null || !context.mounted) return;
    await _run(
      context,
      successMessage: (count) => '已替换 $count 项任务的标签',
      operation: (service, tasks) => service.replaceTags(tasks, tags),
    );
  }

  Future<void> _moveToChecklist(
    BuildContext context,
    ChecklistSelection selection,
  ) => _run(
    context,
    successMessage: (count) => '已移动 $count 项任务',
    operation: (service, tasks) => service.moveToChecklist(
      tasks,
      targetChecklistId: selection.checklistId,
      targetColumnId: selection.columnId,
    ),
  );

  Future<void> _delete(BuildContext context) async {
    final pageProvider = Provider.of<TaskPageProvider>(context, listen: false);
    final count = pageProvider.selectedTaskCount;
    if (count == 0) return;
    final permanently = pageProvider.currentChecklist.isTrash;
    final confirmed = await DialogUtils.showConfirmDialog(
      context: context,
      title: permanently ? '永久删除任务' : '删除任务',
      content: permanently
          ? '确认永久删除选中的 $count 项任务吗？此操作无法撤销。'
          : '确认将选中的 $count 项任务放入垃圾桶吗？',
      confirmText: '删除',
      isDestructive: true,
    );
    if (confirmed != true || !context.mounted) return;
    await _run(
      context,
      successMessage: (count) =>
          permanently ? '已永久删除 $count 项任务' : '已将 $count 项任务放入垃圾桶',
      operation: (service, tasks) =>
          service.delete(tasks, permanently: permanently),
    );
  }

  Future<void> _exportMarkdown(BuildContext context) async {
    final pageProvider = Provider.of<TaskPageProvider>(context, listen: false);
    final checklistProvider = Provider.of<ChecklistProvider>(
      context,
      listen: false,
    );
    final tasks = _selectedTasks(context);
    if (tasks.isEmpty) return;
    final childrenByParent = await _collectSubtaskTree(
      pageProvider.taskRepository,
      tasks,
    );
    if (!context.mounted) return;
    const exporter = TaskMarkdownExporter();
    final content = exporter.format(
      tasks,
      checklistNameOf: (id) => checklistProvider.getById(id).name,
      childrenOf: (task) => childrenByParent[task.id] ?? const [],
    );
    final bytes = Uint8List.fromList(utf8.encode(content));
    try {
      final path = await FilePicker.saveFile(
        dialogTitle: '导出任务为 Markdown',
        fileName: exporter.fileName(DateTime.now()),
        type: FileType.custom,
        allowedExtensions: ['md'],
        bytes: bytes,
      );
      if (path == null) return;
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        await File(path).writeAsBytes(bytes, flush: true);
      }
      if (!context.mounted) return;
      Provider.of<TaskPageProvider>(context, listen: false).clearSelection();
      getIt<AppMessageService>().showSuccess('已导出 ${tasks.length} 项任务至：$path');
    } on Object catch (error) {
      if (!context.mounted) return;
      getIt<AppMessageService>().showError('Markdown 导出失败：$error');
    }
  }

  /// 收集所选任务的全部后代任务，按父任务分组并按自定义顺序返回。
  ///
  /// 仅纳入未删除的子任务；用于导出时让 [TaskMarkdownExporter] 做深度优先遍历。
  Future<Map<int, List<Task>>> _collectSubtaskTree(
    TaskRepository repository,
    Iterable<Task> roots,
  ) async {
    final childrenByParent = <int, List<Task>>{};
    final queue = <int>[for (final task in roots) task.id];
    final visited = <int>{...queue};
    while (queue.isNotEmpty) {
      final parentId = queue.removeAt(0);
      final children = await repository.selectByParentId(parentId);
      children.sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
      });
      childrenByParent[parentId] = children;
      for (final child in children) {
        if (visited.add(child.id)) {
          queue.add(child.id);
        }
      }
    }
    return childrenByParent;
  }

  Future<void> _run(
    BuildContext context, {
    required String Function(int count) successMessage,
    required Future<void> Function(TaskBatchService service, List<Task> tasks)
    operation,
  }) async {
    final pageProvider = Provider.of<TaskPageProvider>(context, listen: false);
    final service = Provider.of<TaskBatchService>(context, listen: false);
    final tasks = _selectedTasks(context);
    if (tasks.isEmpty) return;
    try {
      await operation(service, tasks);
      if (!context.mounted) return;
      pageProvider.clearSelection();
      getIt<AppMessageService>().showSuccess(successMessage(tasks.length));
    } on Object catch (error) {
      if (!context.mounted) return;
      getIt<AppMessageService>().showError('批量操作失败：$error');
    }
  }
}

class _BatchAction extends StatelessWidget {
  const _BatchAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: _BatchActionContent(icon: icon, label: label, color: color),
  );
}

class _BatchActionContent extends StatelessWidget {
  const _BatchActionContent({
    required this.icon,
    required this.label,
    this.color,
  });

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 68,
    height: 68,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: color),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(fontSize: 12, color: color)),
      ],
    ),
  );
}
