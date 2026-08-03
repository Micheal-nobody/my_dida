import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card.dart';
import 'package:my_dida/shared/widgets/dialog_utils.dart';
import 'package:provider/provider.dart';

class DismissibleTaskWrapper extends StatelessWidget {
  const DismissibleTaskWrapper({
    super.key,
    required this.task,
    this.isFirst = false,
    this.isLast = false,
    required this.isTrashList,
    required this.checklistName,
    required this.checklistColor,
  });

  final Task task;
  final bool isFirst;
  final bool isLast;
  final bool isTrashList;
  final String checklistName;
  final Color checklistColor;

  @override
  Widget build(BuildContext context) {
    final taskProvider = Provider.of<TaskProvider>(context, listen: false);
    final messageService = getIt<AppMessageService>();

    return Dismissible(
      key: Key('list_${task.id}'),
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
            await taskProvider.restoreTask(task);
            messageService.showSuccess('任务已还原');
            return false;
          }
          await taskProvider.updateTaskIsDone(task, true);
          return false;
        } else if (direction == DismissDirection.endToStart) {
          return DialogUtils.showDeleteTaskConfirmDialog(context);
        }
        return false;
      },
      onDismissed: (direction) async {
        if (direction == DismissDirection.endToStart) {
          try {
            await taskProvider.deleteTask(task);
            messageService.showSuccess(
              isTrashList ? '任务已永久删除' : UIStrings.taskDeleted,
            );
          } catch (e) {
            messageService.showError('${UIStrings.errorDeleting}: $e');
          }
        }
      },
      child: TaskCard(
        task: task,
        checklistName: checklistName,
        checklistColor: checklistColor,
        isFirst: isFirst,
        isLast: isLast,
      ),
    );
  }
}
