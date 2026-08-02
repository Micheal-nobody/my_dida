import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';

class PomodoroRecordTile extends StatelessWidget {
  final PomodoroRecord record;
  final VoidCallback onDeleteTap;

  const PomodoroRecordTile({
    super.key,
    required this.record,
    required this.onDeleteTap,
  });

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('MM-dd HH:mm').format(record.startTime);
    final taskName = record.taskName ?? '无关联任务';
    final checklistName = record.categoryName ?? '默认收集箱';

    return ListTile(
      leading: Icon(
        record.isCompleted ? Icons.check_circle : Icons.cancel,
        color: record.isCompleted
            ? context.semanticColors.success
            : Theme.of(context).colorScheme.onSurfaceVariant,
        size: 20,
      ),
      title: Text(
        taskName,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: record.isCompleted
              ? Theme.of(context).colorScheme.onSurface
              : Theme.of(context).colorScheme.onSurfaceVariant,
          decoration: record.isCompleted ? null : TextDecoration.lineThrough,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4.0),
        child: Row(
          children: [
            Text(
              checklistName,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              dateStr,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${record.durationMinutes}分钟',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: record.isCompleted
                  ? Theme.of(context).colorScheme.onSurface
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: Icon(
              Icons.delete_outline,
              size: 18,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            onPressed: onDeleteTap,
          ),
        ],
      ),
    );
  }
}
