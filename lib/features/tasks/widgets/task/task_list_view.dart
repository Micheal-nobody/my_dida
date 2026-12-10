import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/icon_constants.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/habits/widgets/habit_check_in_dialog.dart';
import 'package:my_dida/features/tasks/models/task_group.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/grouped_task_section.dart';
import 'package:provider/provider.dart';

class TaskListView extends StatelessWidget {
  const TaskListView({
    required this.groups,
    required this.allChecklists,
    required this.currentChecklist,
    required this.isTodayTasks,
    required this.onSwipeRightOnBlank,
    this.habitProvider,
    super.key,
  });

  final List<TaskGroup> groups;
  final List<ChecklistRef> allChecklists;
  final ChecklistRef currentChecklist;
  final bool isTodayTasks;
  final VoidCallback onSwipeRightOnBlank;
  final HabitProvider? habitProvider;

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
        if (isTodayTasks && habitProvider != null)
          SliverToBoxAdapter(
            child: TodayHabitSection(habitProvider: habitProvider!),
          ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: TaskAreaBlankSpace(
            onSwipeRight: onSwipeRightOnBlank,
            child: sections.isEmpty &&
                    !(isTodayTasks && habitProvider != null)
                ? const Center(child: Text('暂无任务'))
                : null,
          ),
        ),
      ],
    );
  }
}

class TodayHabitSection extends StatelessWidget {
  const TodayHabitSection({super.key, required this.habitProvider});

  final HabitProvider habitProvider;

  @override
  Widget build(BuildContext context) {
    final habits = habitProvider.activeHabits
        .where((h) => !h.isTodaySkipped)
        .toList();
    if (habits.isEmpty) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 4),
                Text(
                  '今日习惯',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          for (final habit in habits) _HabitRow(habit: habit),
        ],
      ),
    );
  }
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({required this.habit});

  final Habit habit;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Consumer<HabitProvider>(
      builder: (context, provider, _) {
        final latest = provider.activeHabits.firstWhere(
          (h) => h.id == habit.id,
          orElse: () => habit,
        );
        final completed = latest.isTodayCompleted;
        final iconData = IconConstants.getIconByName(latest.icon) ?? Icons.star;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: completed
                ? null
                : () => HabitCheckInDialog.show(
                      context: context,
                      habit: latest,
                    ),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    iconData,
                    size: 20,
                    color: completed
                        ? context.semanticColors.success
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child:                         Text(
                      latest.name,
                      style: TextStyle(
                        fontSize: 14,
                        color: colorScheme.onSurface,
                        fontWeight: completed
                            ? FontWeight.normal
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    completed ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 20,
                    color: completed
                        ? context.semanticColors.success
                        : colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        );
      },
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
