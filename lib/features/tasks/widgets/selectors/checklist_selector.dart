import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:provider/provider.dart';

class ChecklistSelector extends StatelessWidget {
  const ChecklistSelector({super.key, required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final taskProvider = context.read<TaskProvider>();

    return Consumer<ChecklistProvider>(
      builder: (context, checklistProvider, child) {
        final allChecklists = checklistProvider.allCheckLists;
        final currentChecklist = allChecklists.firstWhere(
          (box) => box.id == task.checklistId,
          orElse: () => ChecklistVO(
            id: task.checklistId ?? 1,
            name: '收集箱',
            color: Colors.grey,
          ),
        );

        return PopupMenuButton<int?>(
          initialValue: task.checklistId,
          tooltip: '选择清单',
          onSelected: (val) async {
            if (val == task.checklistId) return;
            await taskProvider.updateChecklist(task, val);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('已移动整棵任务树'),
                action: SnackBarAction(
                  label: '撤销',
                  onPressed: taskProvider.undoLastTreeMove,
                ),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[300]!),
              borderRadius: BorderRadius.circular(16),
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
                Text(
                  currentChecklist.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.arrow_drop_down, color: Colors.grey, size: 16),
              ],
            ),
          ),
          itemBuilder: (context) => [
            for (final box in allChecklists)
              PopupMenuItem<int?>(
                value: box.id,
                child: Row(
                  children: [
                    Icon(Icons.folder, color: box.color, size: 18),
                    const SizedBox(width: 8),
                    Text(box.name),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
