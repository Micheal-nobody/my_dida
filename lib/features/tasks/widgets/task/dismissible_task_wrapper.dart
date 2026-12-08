import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/services/task_trash_service.dart';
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
    this.dragHandle,
  });

  final Task task;
  final bool isFirst;
  final bool isLast;
  final bool isTrashList;
  final Widget? dragHandle;

  @override
  Widget build(BuildContext context) {
    final trashService = Provider.of<TaskTrashService>(context, listen: false);
    final completionService = Provider.of<TaskCompletionService>(
      context,
      listen: false,
    );

    final messageService = getIt<AppMessageService>();
    final pageProvider = Provider.of<TaskPageProvider>(context);
    final isSelectionMode = pageProvider.isSelectionMode;
    final card = TaskCard(
      task: task,
      isFirst: isFirst,
      isLast: isLast,
      isSelectionMode: isSelectionMode,
      isSelected: pageProvider.isSelected(task.id),
      onTap: isSelectionMode
          ? () => pageProvider.toggleSelection(task.id)
          : null,
      onLongPress: isSelectionMode
          ? null
          : () => pageProvider.startSelection(task.id),
      dragHandle: isSelectionMode ? null : dragHandle,
    );

    if (isSelectionMode) return card;

    return Dismissible(
      key: Key('dismissible_task_${task.id}'),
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
            await trashService.restore(task.id);
            messageService.showSuccess('任务已还原');
            return false;
          }
          await completionService.setCompleted(task.id, true);
          return false;
        } else if (direction == DismissDirection.endToStart) {
          return DialogUtils.showConfirmDialog(
            context: context,
            title: '永久删除任务',
            content: '确认要删除此任务吗？',
            confirmText: UIStrings.delete,
            isDestructive: true,
          );
        }
        return false;
      },
      onDismissed: (direction) async {
        if (direction == DismissDirection.endToStart) {
          try {
            if (isTrashList) {
              await trashService.deletePermanently(task.id);
            } else {
              await trashService.moveToTrash(task.id);
            }
            messageService.showSuccess(
              isTrashList ? '任务已永久删除' : UIStrings.taskDeleted,
            );
          } catch (e) {
            messageService.showError('${UIStrings.errorDeleting}: $e');
          }
        }
      },
      child: card,
    );
  }
}
