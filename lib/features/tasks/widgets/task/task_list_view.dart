import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_column_group.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/grouped_task_section.dart';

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
