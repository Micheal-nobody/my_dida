import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/widgets/grouped_task_section.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card.dart';
import 'package:provider/provider.dart';

class TaskListView extends StatelessWidget {
  const TaskListView({
    required this.groupedTasks,
    required this.allChecklists,
    required this.currentChecklist,
    required this.isTodayTasks,
    this.physicalGroups = const [],
    super.key,
  });

  final Map<String, List<Task>> groupedTasks;
  final List<ChecklistVO> allChecklists;
  final ChecklistVO currentChecklist;
  final bool isTodayTasks;
  final List<TaskColumnGroup> physicalGroups;

  @override
  Widget build(BuildContext context) {
    if (currentChecklist.isSmartList) {
      final sections = groupedTasks.entries
          .where((entry) => entry.value.isNotEmpty)
          .map(
            (entry) => GroupedTaskSection(
              groupTitle: entry.key,
              tasks: entry.value,
              allChecklists: allChecklists,
              currentChecklist: currentChecklist,
            ),
          )
          .toList();
      return sections.isEmpty
          ? const Center(child: Text('暂无任务'))
          : ListView(children: sections);
    }

    final provider = context.watch<TaskProvider>();
    return ListView(
      children: [
        for (final group in physicalGroups)
          DragTarget<Task>(
            onWillAcceptWithDetails: (details) =>
                provider.canDragCurrentTasks &&
                details.data.parentTaskId == null,
            onAcceptWithDetails: (details) => provider.moveTopLevelTask(
              details.data,
              targetColumnId: group.columnId,
              targetIndex: group.tasks.length,
            ),
            builder: (context, candidates, rejected) => ExpansionTile(
              key: ValueKey('list_group_${group.columnId}'),
              initiallyExpanded: true,
              title: Text('${group.title}  ${group.tasks.length}'),
              children: [
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: group.tasks.length,
                  itemBuilder: (context, index) {
                    final task = group.tasks[index];
                    final card = TaskCard(
                      key: ValueKey('list_task_${task.id}'),
                      task: task,
                      children: provider.childrenOf(task),
                      checklistName: currentChecklist.name,
                      checklistColor: currentChecklist.color,
                      onToggleDone: (value) =>
                          provider.updateTaskIsDone(task, value ?? false),
                      onTap: () => TaskDetailPage.show(context, task),
                    );
                    if (!provider.canDragCurrentTasks) return card;
                    return DragTarget<Task>(
                      onAcceptWithDetails: (details) =>
                          provider.moveTopLevelTask(
                            details.data,
                            targetColumnId: group.columnId,
                            targetIndex: index,
                          ),
                      builder: (context, candidates, rejected) =>
                          LongPressDraggable<Task>(
                            key: ValueKey('list_drag_${task.id}'),
                            data: task,
                            feedback: Material(
                              child: SizedBox(width: 320, child: card),
                            ),
                            child: card,
                          ),
                    );
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }
}
