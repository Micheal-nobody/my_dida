import 'package:flutter/material.dart';
import 'package:my_dida/features/tomato/providers/tomato_provider.dart';
import 'package:my_dida/features/tomato/widgets/associate_task_dialog.dart';
import 'package:provider/provider.dart';

class TimerTaskHeader extends StatelessWidget {
  final Color foregroundColor;
  final Color subForegroundColor;

  const TimerTaskHeader({
    super.key,
    required this.foregroundColor,
    required this.subForegroundColor,
  });

  Future<void> _selectTask(
    BuildContext context,
    TomatoProvider provider,
  ) async {
    final selectedTask = await AssociateTaskDialog.show(context);
    provider.setAssociatedTask(selectedTask);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TomatoProvider>();

    if (provider.activeCustomTomato != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        decoration: BoxDecoration(
          color: foregroundColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.hourglass_bottom_rounded,
              color: foregroundColor,
              size: 22,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '当前预设: ${provider.activeCustomTomato!.name} (${provider.activeCustomTomato!.focusMinutes}分钟)',
                style: TextStyle(
                  color: foregroundColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    } else {
      return GestureDetector(
        onTap: provider.isRunning ? null : () => _selectTask(context, provider),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          decoration: BoxDecoration(
            color: foregroundColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.playlist_add_check_rounded,
                color: foregroundColor,
                size: 22,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  provider.associatedTask != null
                      ? '当前任务: ${provider.associatedTask!.name}'
                      : '关联待办任务开始高效专注...',
                  style: TextStyle(
                    color: foregroundColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (provider.associatedTask != null && !provider.isRunning) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => provider.setAssociatedTask(null),
                  child: Icon(
                    Icons.close_rounded,
                    color: subForegroundColor,
                    size: 18,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
  }
}
