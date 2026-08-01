import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card.dart';
import 'package:my_dida/shared/widgets/dialog_utils.dart';
import 'package:provider/provider.dart';

class GroupedTaskSection extends StatelessWidget {
  final String groupTitle;
  final List<Task> tasks;
  final List<ChecklistVO> allChecklists;
  final ChecklistVO currentChecklist;

  const GroupedTaskSection({
    required this.groupTitle,
    required this.tasks,
    required this.allChecklists,
    required this.currentChecklist,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final taskProvider = Provider.of<TaskProvider>(context, listen: false);
    final messageService = getIt<AppMessageService>();
    final isTrashList = currentChecklist.isTrash;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          collapsedBackgroundColor: Theme.of(
            context,
          ).colorScheme.surfaceContainer,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          collapsedShape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          initiallyExpanded: true,
          title: Row(
            children: [
              Text(
                groupTitle,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${tasks.length}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            ],
          ),
          children: tasks
              .asMap()
              .entries
              .map(
                (entry) => Dismissible(
                  // 分组内的相邻任务卡共享边缘，仅首尾保留外侧圆角。
                  // 索引在滑动背景和卡片之间共用，避免排序后样式错位。
                  key: Key('list_${entry.value.id}'),
                  background: Container(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.only(left: Dimensions.paddingL),
                    color: isTrashList
                        ? Theme.of(context).colorScheme.primary
                        : context.semanticColors.success,
                    child: Icon(
                      isTrashList ? Icons.settings_backup_restore : Icons.check,
                      color: Theme.of(context).colorScheme.onPrimary,
                      size: 28,
                    ),
                  ),
                  secondaryBackground: Container(
                    alignment: Alignment.centerRight,
                    color: Theme.of(context).colorScheme.error,
                    padding: const EdgeInsets.only(right: Dimensions.paddingL),
                    child: Icon(
                      Icons.delete,
                      color: Theme.of(context).colorScheme.onPrimary,
                      size: 28,
                    ),
                  ),
                  confirmDismiss: (direction) async {
                    if (direction == DismissDirection.startToEnd) {
                      if (isTrashList) {
                        await taskProvider.restoreTask(entry.value);
                        messageService.showSuccess('任务已还原');
                        return false;
                      }
                      await taskProvider.updateTaskIsDone(entry.value, true);
                      return false;
                    } else if (direction == DismissDirection.endToStart) {
                      return DialogUtils.showDeleteTaskConfirmDialog(context);
                    }
                    return false;
                  },
                  onDismissed: (direction) async {
                    if (direction == DismissDirection.endToStart) {
                      try {
                        await taskProvider.deleteTask(entry.value);
                        messageService.showSuccess(
                          isTrashList ? '任务已永久删除' : UIStrings.taskDeleted,
                        );
                      } catch (e) {
                        messageService.showError(
                          '${UIStrings.errorDeleting}: $e',
                        );
                      }
                    }
                  },
                  child: TaskCard(
                    task: entry.value,
                    checklistName: entry.value.getChecklistName(allChecklists),
                    checklistColor: entry.value
                        .getChecklist(allChecklists)
                        .color,
                    isFirst: entry.key == 0,
                    isLast: entry.key == tasks.length - 1,
                    onToggleDone: (value) {
                      if (isTrashList) {
                        taskProvider.restoreTask(entry.value);
                        messageService.showSuccess('任务已还原');
                      } else {
                        taskProvider.updateTaskIsDone(entry.value, value!);
                      }
                    },
                    onTap: () {
                      if (isTrashList) {
                        messageService.showInfo('垃圾桶中的任务无法直接查看详情');
                      } else {
                        TaskDetailPage.show(context, entry.value);
                      }
                    },
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}
