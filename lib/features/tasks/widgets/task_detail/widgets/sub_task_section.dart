import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card/task_checkbox.dart';
import 'package:provider/provider.dart';

class SubTaskSection extends StatelessWidget {
  const SubTaskSection({this.onToggleSubTask, super.key, required this.taskId});

  final int taskId;
  final void Function(Task subTask, bool isDone)? onToggleSubTask;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final taskProvider = Provider.of<TaskProvider>(context, listen: false);
    final taskCommands = Provider.of<TaskCompletionService>(
      context,
      listen: false,
    );

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
        child: FutureBuilder<List<Task>>(
          future: taskProvider.getSubTasksByParentId(taskId),
          builder: (context, snapshot) {
            final List<Task> subs = snapshot.data ?? [];
            if (subs.isEmpty) {
              return const SizedBox.shrink();
            }
            final completedCount = subs.where((task) => task.isDone).length;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 4),
                  child: Row(
                    children: [
                      Text(
                        '子任务',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$completedCount/${subs.length}',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                for (final task in subs)
                  ListTile(
                    dense: true,
                    minLeadingWidth: 24,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: TaskCheckbox(
                      value: task.isDone,
                      onChanged: (v) async {
                        await taskCommands.setCompleted(task.id, v);
                      },
                    ),
                    title: GestureDetector(
                      onTap: () {
                        context.push('/tasks/${task.id}');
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
            );
          },
        ),
      ),
    );
  }
}
