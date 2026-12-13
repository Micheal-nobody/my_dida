import 'package:flutter/material.dart';
import 'package:my_dida/core/utils/time_formatter.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card/task_checkbox.dart';
import 'package:provider/provider.dart';

class SubTaskSection extends StatelessWidget {
  const SubTaskSection({
    this.onToggleSubTask,
    super.key,
    required this.taskId,
    required this.visibleRange,
  });

  final int taskId;
  final TaskVisibleRange visibleRange;
  final void Function(Task subTask, bool isDone)? onToggleSubTask;

  List<Task> _orderedSubTasks(List<Task> tasks) {
    final List<Task> filtered;
    switch (visibleRange) {
      case TaskVisibleRange.undone:
        filtered = tasks.where((t) => !t.isDone).toList();
        break;
      case TaskVisibleRange.done:
        filtered = tasks.where((t) => t.isDone).toList();
        break;
      case TaskVisibleRange.all:
        filtered = tasks;
        break;
    }
    return [
      ...filtered.where((task) => !task.isDone),
      ...filtered.where((task) => task.isDone),
    ];
  }

  Widget? _buildSubtitle(BuildContext context, Task task) {
    final colorScheme = Theme.of(context).colorScheme;
    final dateText = TimeFormatter.formatTaskDate(
      TaskScheduleDomain().wallAnchor(TaskSchedule.fromTask(task)),
    );
    final hasRecurrence = !task.rrule.isNone;
    if (dateText.isEmpty && !hasRecurrence) return null;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dateText.isNotEmpty)
          Text(
            dateText,
            style: TextStyle(
              fontSize: 11,
              color: task.isDone
                  ? colorScheme.onSurfaceVariant
                  : colorScheme.primary,
            ),
          ),
        if (dateText.isNotEmpty && hasRecurrence) const SizedBox(width: 4),
        if (hasRecurrence)
          Icon(
            Icons.repeat_rounded,
            size: 12,
            color: task.isDone
                ? colorScheme.onSurfaceVariant
                : colorScheme.primary,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final taskProvider = Provider.of<TaskProvider>(context, listen: false);
    final taskCommands = Provider.of<TaskCompletionService>(
      context,
      listen: false,
    );

    return FutureBuilder<List<Task>>(
      future: taskProvider.getSubTasksByParentId(taskId),
      builder: (context, snapshot) {
        final List<Task> subs = _orderedSubTasks(snapshot.data ?? []);
        if (subs.isEmpty) {
          return const SizedBox.shrink();
        }
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final task in subs)
                ListTile(
                  dense: true,
                  minLeadingWidth: 24,
                  contentPadding: EdgeInsets.zero,
                  leading: TaskCheckbox(
                    value: task.isDone,
                    onChanged: (v) async {
                      await taskCommands.setCompleted(task.id, v);
                    },
                  ),
                  subtitle: _buildSubtitle(context, task),
                  title: GestureDetector(
                    onTap: () {
                      TaskDetailPage.show(
                        context,
                        task,
                        initialChildSize: 1.0,
                        snapSizes: const [1.0],
                      );
                    },
                    child: Text(
                      task.name,
                      style: TextStyle(
                        color: task.isDone
                            ? colorScheme.onSurfaceVariant
                            : colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
