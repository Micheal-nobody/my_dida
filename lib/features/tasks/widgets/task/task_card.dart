import 'package:flutter/material.dart';
import 'package:my_dida/core/utils/time_formatter.dart';
import 'package:my_dida/features/tasks/models/task.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    required this.task,
    required this.checklistName,
    this.checklistColor,
    this.onToggleDone,
    this.onTap,
    this.children = const [],
    this.isFirst = true,
    this.isLast = true,
    super.key,
  });

  final Task task;
  final String checklistName;
  final Color? checklistColor;
  final void Function(bool?)? onToggleDone;
  final VoidCallback? onTap;
  final List<Task> children;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 10),
      elevation: 0,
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
            if (checklistColor != null)
              Container(width: 4, color: checklistColor),
            Expanded(
              child: ListTile(
                titleAlignment: ListTileTitleAlignment.titleHeight,
                // 任务完成状态，复选框边框颜色与优先级一致
                leading: SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: task.isDone,
                    onChanged: onToggleDone,
                    activeColor: Theme.of(context).colorScheme.primary,
                    side: BorderSide(color: task.priority.color, width: 2),
                  ),
                ),

                // 任务名称
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        task.name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          decoration: task.isDone
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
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

                // 任务时间、所属收藏夹
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Row(
                          children: [
                            Text(
                              TimeFormatter.formatTaskDate(
                                task.scheduleAnchor,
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
                            checklistName,
                            style: const TextStyle(
                              color: Colors.grey,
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
                onTap: onTap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
