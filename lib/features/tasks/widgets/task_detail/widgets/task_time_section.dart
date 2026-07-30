import 'package:flutter/material.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/core/utils/time_formatter.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/widgets/task_date_time_picker.dart';
import 'package:provider/provider.dart';

class TaskTimeSection extends StatelessWidget {
  const TaskTimeSection({required this.task, super.key});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final taskProvider = context.read<TaskProvider>();
    final messageService = getIt<AppMessageService>();

    return Consumer<TaskProvider>(
      builder: (context, provider, child) {
        final updatedTask = provider.tasks.firstWhere(
          (t) => t.id == task.id,
          orElse: () => task,
        );

        return Row(
          children: [
            const SizedBox(width: 12),
            GestureDetector(
              onTap: () async {
                await taskProvider.updateTaskIsDone(
                  updatedTask,
                  !updatedTask.isDone,
                );
                if (!context.mounted) return;
                if (updatedTask.isDone) {
                  messageService.showInfo('任务已取消完成');
                } else {
                  messageService.showSuccess('任务已完成！');
                }
              },
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: updatedTask.isDone ? Colors.green : Colors.grey,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(4),
                  color: updatedTask.isDone ? Colors.green : Colors.transparent,
                ),
                child: updatedTask.isDone
                    ? const Icon(Icons.check, color: Colors.white, size: 16)
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: () => _showDatePicker(context, updatedTask),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule, color: Colors.orange, size: 14),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        updatedTask.time.scheduleKind !=
                                TaskScheduleKind.unscheduled
                            ? _formatTaskTime(updatedTask)
                            : '选择时间或重复',
                        style: const TextStyle(
                          color: Colors.orange,
                          fontWeight: FontWeight.w500,
                          fontSize: 12,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  String _formatDateTime(DateTime dateTime) =>
      TimeFormatter.formatTaskDateTime(dateTime);

  String _formatTaskTime(Task task) {
    final value = task.time.scheduleKind == TaskScheduleKind.range
        ? '${_formatDateTime(task.time.startTime!)} - ${_formatDateTime(task.time.endTime!)}'
        : '截止 ${_formatDateTime(task.time.endTime!)}';
    final mode = switch (task.time.mode) {
      TaskTimeMode.fixed => '固定',
      TaskTimeMode.floating => '浮动',
      TaskTimeMode.allDay => '全天',
    };
    return '$value · $mode · ${task.time.timezone}';
  }

  Future<void> _showDatePicker(BuildContext context, Task task) async {
    await TaskDateTimePicker.showForTask(context: context, task: task);
  }
}
