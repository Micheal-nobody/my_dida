import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task_group.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/grouped_task_section.dart';

class TaskListView extends StatelessWidget {
  const TaskListView({
    required this.groups,
    required this.allChecklists,
    required this.currentChecklist,
    required this.isTodayTasks,
    required this.onSwipeRightOnBlank,
    super.key,
  });

  final List<TaskGroup> groups;
  final List<ChecklistVO> allChecklists;
  final ChecklistVO currentChecklist;
  final bool isTodayTasks;
  final VoidCallback onSwipeRightOnBlank;

  @override
  Widget build(BuildContext context) {
    final sections = groups
        .where((group) => group.tasks.isNotEmpty)
        .map(
          (group) => GroupedTaskSection(
            groupTitle: group.label,
            tasks: group.tasks,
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
            child: sections.isEmpty ? const Center(child: Text('暂无任务')) : null,
          ),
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
