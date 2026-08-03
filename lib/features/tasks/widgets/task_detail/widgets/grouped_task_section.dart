import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/widgets/task/dismissible_task_wrapper.dart';

class GroupedTaskSection extends StatelessWidget {
  final String groupTitle;
  final List<Task> tasks;
  final List<ChecklistVO> allChecklists;
  final ChecklistVO currentChecklist;

  const GroupedTaskSection({
    required this.groupTitle,
    required this.tasks,
    required this.allChecklists,
    required this.currentChecklist,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final isTrashList = currentChecklist.isTrash;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
          collapsedBackgroundColor: Theme.of(
            context,
          ).colorScheme.surfaceContainerLowest,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          collapsedShape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          initiallyExpanded: true,
          title: Row(
            children: [
              Text(
                groupTitle,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${tasks.length}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            ],
          ),
          children: [
            for (final entry in tasks.asMap().entries)
              DismissibleTaskWrapper(
                task: entry.value,
                isFirst: entry.key == 0,
                isLast: entry.key == tasks.length - 1,
                isTrashList: isTrashList,
                checklistName: entry.value.getChecklistName(allChecklists),
                checklistColor: entry.value.getChecklist(allChecklists).color,
              ),

            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
