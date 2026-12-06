import 'package:flutter/material.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/utils/time_formatter.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/services/active_reminder_manager.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';
import 'package:provider/provider.dart';

class TaskRemindDialog extends StatelessWidget {
  const TaskRemindDialog({required this.task, super.key});

  final Task task;

  static Future<TaskRemindAction?> show(BuildContext context, Task task) =>
      showModalBottomSheet<TaskRemindAction>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => TaskRemindDialog(task: task),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final scheduleAnchor = TaskScheduleDomain().wallAnchor(
      TaskSchedule.fromTask(task),
    );
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).canvasColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Icon(
                Icons.notifications_active,
                color: Theme.of(context).colorScheme.primary,
                size: 24,
              ),
              const SizedBox(width: 8),
              const Text(
                '任务提醒',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () =>
                    Navigator.pop(context, TaskRemindAction.acknowledged),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Task Name
          Text(
            task.name,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          // Time
          if (scheduleAnchor != null)
            Row(
              children: [
                Icon(
                  Icons.access_time,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '时间: ${TimeFormatter.formatTaskDate(scheduleAnchor, now: now)}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          if (task.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.description,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    task.description,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 14,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(fontSize: 14),
                  ),
                  onPressed: () async {
                    await getIt<ActiveReminderManager>().snooze(
                      task.id,
                      const Duration(minutes: 15),
                    );
                    if (context.mounted) {
                      Navigator.pop(context, TaskRemindAction.snoozed);
                    }
                  },
                  child: const Text('稍后提醒'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(fontSize: 14),
                  ),
                  onPressed: () =>
                      Navigator.pop(context, TaskRemindAction.acknowledged),
                  child: const Text('我知道了'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    shape: const StadiumBorder(),
                    elevation: 0,
                    textStyle: const TextStyle(fontSize: 14),
                  ),
                  onPressed: () async {
                    final taskCommands = Provider.of<TaskCompletionService>(
                      context,
                      listen: false,
                    );
                    await taskCommands.setCompleted(task.id, true);
                    if (context.mounted) {
                      Navigator.pop(context, TaskRemindAction.completed);
                    }
                  },
                  child: const Text('完成'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum TaskRemindAction { acknowledged, snoozed, completed }
