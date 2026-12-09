import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/services/task_trash_service.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card.dart';
import 'package:my_dida/shared/widgets/dialog_utils.dart';
import 'package:provider/provider.dart';

class DismissibleTaskWrapper extends StatefulWidget {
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
  State<DismissibleTaskWrapper> createState() => _DismissibleTaskWrapperState();
}

class _DismissibleTaskWrapperState extends State<DismissibleTaskWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _exitController;
  late final Animation<double> _exitAnimation;
  late final Animation<double> _sizeAnimation;
  late final Animation<double> _fadeAnimation;
  bool _animating = false;
  bool? _pendingValue;

  @override
  void initState() {
    super.initState();
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _exitAnimation = CurvedAnimation(
      parent: _exitController,
      curve: Curves.easeInOutCubic,
    );
    _sizeAnimation = Tween<double>(begin: 1, end: 0).animate(_exitAnimation);
    _fadeAnimation = Tween<double>(begin: 1, end: 0).animate(_exitAnimation);
  }

  @override
  void dispose() {
    _exitController.dispose();
    super.dispose();
  }

  bool _shouldAnimate(bool value) {
    if (widget.isTrashList) return false;
    if (value == widget.task.isDone) return false;
    final pageProvider = Provider.of<TaskPageProvider>(context, listen: false);
    if (pageProvider.currentChecklist.isCompleted) return true;
    return pageProvider.viewState.visibleRange != TaskVisibleRange.all;
  }

  Future<void> _toggleCompleted(bool value) async {
    if (_animating) return;
    if (!_shouldAnimate(value)) {
      await _applyCompleted(value);
      return;
    }
    setState(() {
      _animating = true;
      _pendingValue = value;
    });
    await _exitController.forward();
    if (!mounted) return;
    await _applyCompleted(value);
  }

  Future<void> _applyCompleted(bool value) async {
    try {
      await Provider.of<TaskCompletionService>(
        context,
        listen: false,
      ).setCompleted(widget.task.id, value);
      if (!mounted) return;
      setState(() {
        _animating = false;
        _pendingValue = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      _exitController.reset();
      setState(() {
        _animating = false;
        _pendingValue = null;
      });
      getIt<AppMessageService>().showError('更新完成状态失败：$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final trashService = Provider.of<TaskTrashService>(context, listen: false);
    final messageService = getIt<AppMessageService>();
    final pageProvider = Provider.of<TaskPageProvider>(context);
    final isSelectionMode = pageProvider.isSelectionMode;
    final card = TaskCard(
      task: widget.task,
      isFirst: widget.isFirst,
      isLast: widget.isLast,
      isSelectionMode: isSelectionMode,
      isSelected: pageProvider.isSelected(widget.task.id),
      onCompletedToggle: _toggleCompleted,
      completedOverride: _pendingValue,
      onTap: isSelectionMode
          ? () => pageProvider.toggleSelection(widget.task.id)
          : null,
      onLongPress: isSelectionMode
          ? null
          : () => pageProvider.startSelection(widget.task.id),
      dragHandle: isSelectionMode ? null : widget.dragHandle,
    );

    return SizeTransition(
      sizeFactor: _sizeAnimation,
      alignment: Alignment.topLeft,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: isSelectionMode
            ? card
            : Dismissible(
                key: Key('dismissible_task_${widget.task.id}'),
                background: Container(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.only(left: Dimensions.paddingL),
                  color: widget.isTrashList
                      ? Theme.of(context).colorScheme.primary
                      : context.semanticColors.success,
                  child: Icon(
                    widget.isTrashList
                        ? Icons.settings_backup_restore
                        : Icons.check,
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
                    if (widget.isTrashList) {
                      await trashService.restore(widget.task.id);
                      messageService.showSuccess('任务已还原');
                      return false;
                    }
                    await _toggleCompleted(true);
                    return false;
                  } else if (direction == DismissDirection.endToStart) {
                    return DialogUtils.showConfirmDialog(
                      context: context,
                      title: '永久删除任务',
                      content: '确认要删除此任务吗？',
                      confirmText: '删除',
                      isDestructive: true,
                    );
                  }
                  return false;
                },
                onDismissed: (direction) async {
                  if (direction == DismissDirection.endToStart) {
                    try {
                      if (widget.isTrashList) {
                        await trashService.deletePermanently(widget.task.id);
                      } else {
                        await trashService.moveToTrash(widget.task.id);
                      }
                    } catch (e) {
                      messageService.showError('删除出现错误:: $e');
                    }
                  }
                },
                child: card,
              ),
      ),
    );
  }
}
