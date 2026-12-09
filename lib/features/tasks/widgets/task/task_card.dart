import 'package:flutter/material.dart';
import 'package:my_dida/core/utils/time_formatter.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card/inline_markdown_text.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card/task_checkbox.dart';
import 'package:provider/provider.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    this.children = const [],
    this.isFirst = false,
    this.isLast = false,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.completedOverride,
    this.onCompletedToggle,
    this.onTap,
    this.onLongPress,
    this.dragHandle,
  });

  final Task task;
  final List<Task> children;
  final bool isFirst;
  final bool isLast;
  final bool isSelectionMode;
  final bool isSelected;
  final bool? completedOverride;
  final void Function(bool value)? onCompletedToggle;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? dragHandle;

  @override
  Widget build(BuildContext context) {
    final taskCommands = Provider.of<TaskCompletionService>(
      context,
      listen: false,
    );
    final checklist = Provider.of<ChecklistProvider>(
      context,
    ).getById(task.checklistId);
    final description = task.description.trim();

    final now = DateTime.now();
    final scheduleAnchor = TaskScheduleDomain().wallAnchor(
      TaskSchedule.fromTask(task),
    );
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: isSelected
          ? Theme.of(
              context,
            ).colorScheme.primaryContainer.withValues(alpha: 0.45)
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: isFirst ? const Radius.circular(12) : Radius.zero,
          bottom: isLast ? const Radius.circular(12) : Radius.zero,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: checklist.color),
            Expanded(
              child: ListTile(
                titleAlignment: ListTileTitleAlignment.titleHeight,
                // 多选时显示选择框；普通模式复选框边框颜色与优先级一致
                leading: TaskCheckbox(
                  value: isSelectionMode
                      ? isSelected
                      : (completedOverride ?? task.isDone),
                  onChanged: isSelectionMode
                      ? (onTap == null ? null : (_) => onTap!())
                      : (onCompletedToggle ??
                            (value) =>
                                taskCommands.setCompleted(task.id, value)),
                  borderColor: isSelectionMode ? null : task.priority.color,
                ),

                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 任务名称
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            task.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            softWrap: false,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (task.tags.isNotEmpty)
                          ...task.tags.map(
                            (tag) => Container(
                              margin: const EdgeInsets.only(left: 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                tag,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (description.isNotEmpty)
                      InlineMarkdownText(
                        description,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 10,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),

                    // 任务时间、所属清单
                    Row(
                      children: [
                        Row(
                          children: [
                            Text(
                              TimeFormatter.formatTaskDate(
                                scheduleAnchor,
                                now: now,
                              ),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontSize: 12,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (!task.rrule.isNone) ...[
                              const SizedBox(width: 4),
                              Icon(
                                Icons.repeat_rounded,
                                size: 14,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ],
                          ],
                        ),

                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            checklist.name,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    for (final child in children)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 8),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.subdirectory_arrow_right,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                child.name,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  decoration: child.isDone
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                trailing: dragHandle,
                onTap: onTap ?? () => TaskDetailPage.show(context, task),
                onLongPress: onLongPress,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
