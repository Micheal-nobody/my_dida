import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/grouped_task_section.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card.dart';
import 'package:provider/provider.dart';

class TaskListView extends StatelessWidget {
  const TaskListView({
    required this.groupedTasks,
    required this.allChecklists,
    required this.currentChecklist,
    required this.isTodayTasks,
    required this.onSwipeRightOnBlank,
    this.physicalGroups = const [],
    super.key,
  });

  final Map<String, List<Task>> groupedTasks;
  final List<ChecklistVO> allChecklists;
  final ChecklistVO currentChecklist;
  final bool isTodayTasks;
  final VoidCallback onSwipeRightOnBlank;
  final List<TaskColumnGroup> physicalGroups;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    if (provider.groupBy != TaskGroupBy.custom) {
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
      return CustomScrollView(
        slivers: [
          if (sections.isNotEmpty) SliverList.list(children: sections),
          SliverFillRemaining(
            hasScrollBody: false,
            child: TaskAreaBlankSpace(
              onSwipeRight: onSwipeRightOnBlank,
              child: sections.isEmpty
                  ? const Center(child: Text('暂无任务'))
                  : null,
            ),
          ),
        ],
      );
    }

    return CustomScrollView(
      slivers: [
        SliverList.list(
          children: [
            for (final group in physicalGroups)
              if (group.tasks.isNotEmpty)
                DragTarget<Task>(
                  onWillAcceptWithDetails: (details) =>
                      provider.canDragCurrentTasks &&
                      details.data.parentTaskId == null,
                  onAcceptWithDetails: (details) => provider.moveTaskToGroup(
                    details.data,
                    groupTitle: group.title,
                    columnId: group.columnId,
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
                            isFirst: index == 0,
                            isLast: index == group.tasks.length - 1,
                            onToggleDone: (value) =>
                                provider.updateTaskIsDone(task, value ?? false),
                            onTap: () => TaskDetailPage.show(context, task),
                          );
                          if (!provider.canDragCurrentTasks) return card;
                          return DragTarget<Task>(
                            onAcceptWithDetails: (details) =>
                                provider.moveTaskToGroup(
                                  details.data,
                                  groupTitle: group.title,
                                  columnId: group.columnId,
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
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: TaskAreaBlankSpace(onSwipeRight: onSwipeRightOnBlank),
        ),
      ],
    );
  }
}

class TaskAreaBlankSpace extends StatelessWidget {
  const TaskAreaBlankSpace({required this.onSwipeRight, this.child, super.key});

  static const double _minimumSwipeVelocity = 200;

  final VoidCallback onSwipeRight;
  final Widget? child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey('task_area_blank_swipe'),
    behavior: HitTestBehavior.opaque,
    onHorizontalDragEnd: (details) {
      if ((details.primaryVelocity ?? 0) > _minimumSwipeVelocity) {
        onSwipeRight();
      }
    },
    child: child ?? const SizedBox.expand(),
  );
}
