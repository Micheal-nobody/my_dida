import 'package:flutter/material.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/widgets/selectors/checklist_selector.dart';
import 'package:my_dida/features/tasks/widgets/selectors/date_time_selector.dart';
import 'package:my_dida/features/tasks/widgets/selectors/task_priority_selector.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/associate_main_task_dialog.dart';
import 'package:provider/provider.dart';

class TaskDetailHeader extends StatelessWidget {
  const TaskDetailHeader({required this.task, this.onDelete, super.key});

  final Task task;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final taskProvider = context.read<TaskProvider>();

    return Consumer<TaskProvider>(
      builder: (context, provider, child) {
        final updatedTask = provider.tasks.firstWhere(
          (t) => t.id == task.id,
          orElse: () => task,
        );
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          decoration: BoxDecoration(
            color: Theme.of(context).canvasColor,
            border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 第一行：checklist选择、优先级选择、更多功能
              Row(
                children: [
                  ChecklistSelector(
                    value: updatedTask.checklistId == null
                        ? null
                        : ChecklistSelection(
                            checklistId: updatedTask.checklistId!,
                            columnId: updatedTask.columnId,
                          ),
                    onChanged: (selection) async {
                      if (selection.checklistId == updatedTask.checklistId &&
                          selection.columnId == updatedTask.columnId) {
                        return;
                      }
                      await taskProvider.updateChecklist(
                        updatedTask,
                        selection.checklistId,
                        columnId: selection.columnId,
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('已移动整棵任务树'),
                          action: SnackBarAction(
                            label: '撤销',
                            onPressed: taskProvider.undoLastTreeMove,
                          ),
                        ),
                      );
                    },
                  ),
                  const Spacer(),

                  TaskPrioritySelector(
                    value: updatedTask.priority,
                    onChanged: (priority) =>
                        taskProvider.updatePriority(updatedTask, priority),
                  ),
                  const SizedBox(width: 4),

                  // 更多功能
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    tooltip: '更多功能',
                    onSelected: (value) async {
                      switch (value) {
                        case 'associate':
                          AssociateMainTaskDialog.show(context, updatedTask);
                          break;
                        case 'pin':
                          await taskProvider.togglePin(updatedTask);
                          break;
                        case 'delete':
                          onDelete?.call();
                          await taskProvider.deleteTask(updatedTask);
                          if (context.mounted) {
                            Navigator.of(context).pop();
                          }
                          break;
                        case 'copy':
                          await taskProvider.copyTask(updatedTask);
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'pin',
                        child: Row(
                          children: [
                            Icon(
                              updatedTask.isPinned
                                  ? Icons.push_pin
                                  : Icons.push_pin_outlined,
                              color: updatedTask.isPinned
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Text(updatedTask.isPinned ? '取消置顶' : '置顶任务'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'associate',
                        child: Row(
                          children: [
                            Icon(Icons.link, color: Colors.orange),
                            SizedBox(width: 8),
                            Text('关联主任务'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, color: Colors.red),
                            SizedBox(width: 8),
                            Text('删除'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'copy',
                        child: Row(
                          children: [
                            Icon(Icons.copy, color: Colors.blue),
                            SizedBox(width: 8),
                            Text('复制'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 第二行：任务完成框，任务时间
              Row(
                children: [
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: () async {
                      await taskProvider.updateTaskIsDone(
                        updatedTask,
                        !updatedTask.isDone,
                      );
                    },
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: updatedTask.isDone
                          ? Icon(
                              Icons.check,
                              color: Theme.of(context).colorScheme.primary,
                              size: 16,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DateTimeSelector(
                      isHighlight: true,
                      initialTime: updatedTask.time,
                      onChanged: (result) async {
                        final mutation = await taskProvider.applyTaskSchedule(
                          task,
                          TaskSchedule(
                            time: result.time,
                            repeat: result.repeat,
                            notificationEnabled: result.notificationEnabled,
                            reminderOffsets: result.reminderOffsets,
                            allDayReminders: result.allDayReminders,
                          ),
                        );
                        for (final warning in mutation.warnings) {
                          getIt<AppMessageService>().showWarning(
                            warning.message,
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
