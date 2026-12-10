import 'package:flutter/material.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/services/task_classification_service.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/services/task_creation_service.dart';
import 'package:my_dida/features/tasks/services/task_organization_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_service.dart';
import 'package:my_dida/features/tasks/widgets/selectors/checklist_selector.dart';
import 'package:my_dida/features/tasks/widgets/selectors/date_time_selector.dart';
import 'package:my_dida/features/tasks/widgets/selectors/task_priority_selector.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card/task_checkbox.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/associate_main_task_dialog.dart';
import 'package:my_dida/shared/widgets/inline_editable_text_field.dart';
import 'package:provider/provider.dart';

class TaskDetailHeader extends StatelessWidget {
  const TaskDetailHeader({
    required this.task,
    required this.onRename,
    this.onDelete,
    this.draggableController,
    this.snapSizes,
    super.key,
  });

  final Task task;
  final Future<void> Function(String name) onRename;
  final VoidCallback? onDelete;
  final DraggableScrollableController? draggableController;
  final List<double>? snapSizes;

  @override
  Widget build(BuildContext context) {
    final taskProvider = context.read<TaskProvider>();
    final taskPageProvider = context.read<TaskPageProvider>();
    final organizationService = Provider.of<TaskOrganizationService>(
      context,
      listen: false,
    );
    final classificationService = context.read<TaskClassificationService>();
    final completionService = context.read<TaskCompletionService>();
    final creationService = context.read<TaskCreationService>();
    final scheduleService = context.read<TaskScheduleService>();
    final updatedTask = taskProvider.tasks.firstWhere(
      (t) => t.id == task.id,
      orElse: () => task,
    );

    final colorScheme = Theme.of(context).colorScheme;
    final snapSizes = this.snapSizes ?? const <double>[0.6, 1.0];
    final draggableController = this.draggableController;

    return GestureDetector(
      // header 位于不可滑动区域，手动接管纵向拖动以驱动 BottomSheet 吸附
      onVerticalDragUpdate: (details) {
        final controller = draggableController;
        if (controller == null || !controller.isAttached) return;
        final screenHeight = MediaQuery.of(context).size.height;
        if (screenHeight <= 0) return;
        final primaryDelta = details.primaryDelta;
        if (primaryDelta == null) return;
        final target = (controller.size - primaryDelta / screenHeight).clamp(
          0.0,
          1.0,
        );
        controller.jumpTo(target);
      },
      onVerticalDragEnd: (_) {
        final controller = draggableController;
        if (controller == null || !controller.isAttached) return;
        final current = controller.size;
        final nearest = snapSizes.reduce(
          (a, b) => (a - current).abs() < (b - current).abs() ? a : b,
        );
        controller.animateTo(
          nearest,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 第一行：所属清单、优先级属性与更多操作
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
                    await organizationService.moveTree(
                      updatedTask.id,
                      targetColumnId: selection.columnId,
                      targetChecklistId: selection.checklistId,
                    );
                  },
                ),
                const Spacer(),
                TaskPrioritySelector(
                  value: updatedTask.priority,
                  onChanged: (priority) => classificationService.setPriority(
                    updatedTask.id,
                    priority,
                  ),
                ),
                const SizedBox(width: 4),
                // 更多功能
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  tooltip: '更多功能',
                  onSelected: (value) async {
                    switch (value) {
                      case 'associate':
                        AssociateMainTaskDialog.show(context, updatedTask);
                        break;
                      case 'skip':
                        final mutation = await scheduleService
                            .skipCurrentOccurrence(
                              updatedTask.id,
                              expectedRevision: updatedTask.revision,
                            );
                        for (final warning in mutation.warnings) {
                          getIt<AppMessageService>().showWarning(
                            warning.message,
                          );
                        }
                        break;
                      case 'pin':
                        await organizationService.setPinned(
                          updatedTask.id,
                          !updatedTask.isPinned,
                        );
                        break;
                      case 'delete':
                        await taskPageProvider.deleteTask(updatedTask);
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                        break;
                      case 'copy':
                        await creationService.duplicateTree(updatedTask.id);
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
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Text(updatedTask.isPinned ? '取消置顶' : '置顶任务'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'associate',
                      child: Row(
                        children: [
                          Icon(Icons.link, color: colorScheme.onSurfaceVariant),
                          const SizedBox(width: 8),
                          const Text('关联主任务'),
                        ],
                      ),
                    ),
                    if (!updatedTask.rrule.isNone)
                      PopupMenuItem(
                        value: 'skip',
                        child: Row(
                          children: [
                            Icon(
                              Icons.skip_next,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            const Text('跳过本次'),
                          ],
                        ),
                      ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete, color: colorScheme.error),
                          const SizedBox(width: 8),
                          const Text('删除'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'copy',
                      child: Row(
                        children: [
                          Icon(Icons.copy, color: colorScheme.onSurfaceVariant),
                          const SizedBox(width: 8),
                          const Text('复制'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 第二行：完成状态与时间
            Row(
              children: [
                TaskCheckbox(
                  value: updatedTask.isDone,
                  onChanged: (newValue) async {
                    await completionService.setCompleted(
                      updatedTask.id,
                      newValue,
                    );
                  },
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DateTimeSelector(
                        icon: const SizedBox.shrink(),
                        isHighlight: true,
                        initialTime: updatedTask.time,
                        loadSchedule: () =>
                            scheduleService.scheduleOf(updatedTask.id),
                        onChanged: (result) async {
                          final mutation = await scheduleService.reschedule(
                            task.id,
                            TaskSchedule(
                              time: result.time,
                              repeat: result.repeat,
                              notificationEnabled: result.notificationEnabled,
                              reminderOffsets: result.reminderOffsets,
                              allDayReminders: result.allDayReminders,
                            ),
                            expectedRevision: updatedTask.revision,
                          );
                          for (final warning in mutation.warnings) {
                            getIt<AppMessageService>().showWarning(
                              warning.message,
                            );
                          }
                        },
                      ),
                      if (!updatedTask.rrule.isNone)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                updatedTask.rrule.toReadableString(
                                  updatedTask.time.startTime,
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.repeat,
                                size: 14,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),

            // 父任务链接
            if (updatedTask.parentTaskId != null)
              FutureBuilder<Task?>(
                future: taskProvider.getTaskByParentId(
                  updatedTask.parentTaskId!,
                ),
                builder: (context, snapshot) {
                  if (!snapshot.hasData || snapshot.data == null) {
                    return const SizedBox.shrink();
                  }
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () {
                        TaskDetailPage.show(
                          context,
                          snapshot.data!,
                          initialChildSize: 1.0,
                          snapSizes: const [1.0],
                        );
                      },
                      icon: Icon(
                        Icons.arrow_upward_rounded,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      label: Text(
                        '父任务: ${snapshot.data!.name}',
                        style: TextStyle(
                          fontSize: 13,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        minimumSize: Size.zero,
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 4),

            // 第三行：任务标题
            InlineEditableTextField(
              key: ValueKey('title_${updatedTask.id}'),
              value: updatedTask.name,
              onSubmit: onRename,
              padding: EdgeInsets.zero,
              maxLines: null,
              textInputAction: TextInputAction.done,
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
