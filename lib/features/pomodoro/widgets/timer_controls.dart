import 'package:flutter/material.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/shared/widgets/dialog_utils.dart';
import 'package:provider/provider.dart';

class TimerControls extends StatelessWidget {
  final Color backgroundColor;
  final Color foregroundColor;
  final Color buttonBgColor;
  final bool isWhiteMode;

  const TimerControls({
    super.key,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.buttonBgColor,
    required this.isWhiteMode,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PomodoroProvider>();
    final startLabel = switch (provider.status) {
      PomodoroStatus.shortBreak => '开始休息',
      PomodoroStatus.longBreak => '开始长休',
      _ => '开始专注',
    };

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (!provider.isRunning) ...[
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: isWhiteMode
                  ? Theme.of(context).colorScheme.surfaceContainerHighest
                  : buttonBgColor,
              foregroundColor: foregroundColor,
              padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
              elevation: isWhiteMode ? 0 : 4,
            ),
            onPressed: provider.start,
            icon: const Icon(Icons.play_arrow_rounded, size: 24),
            label: Text(
              startLabel,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ] else ...[
          if (provider.isPaused) ...[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: isWhiteMode
                    ? Theme.of(context).colorScheme.surfaceContainerHighest
                    : buttonBgColor,
                foregroundColor: foregroundColor,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: isWhiteMode ? 0 : 4,
              ),
              onPressed: provider.resume,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('继续'),
            ),
          ] else ...[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: foregroundColor.withValues(alpha: 0.1),
                foregroundColor: foregroundColor,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: 0,
              ),
              onPressed: provider.pause,
              icon: const Icon(Icons.pause_rounded),
              label: const Text('暂停'),
            ),
          ],
          const SizedBox(width: 16),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
              elevation: 0,
            ),
            onPressed: () => _confirmAbandon(context, provider),
            icon: const Icon(Icons.stop_rounded),
            label: Text(provider.status == PomodoroStatus.focus ? '放弃' : '跳过'),
          ),
        ],
      ],
    );
  }

  Future<void> _confirmAbandon(
    BuildContext context,
    PomodoroProvider provider,
  ) async {
    if (provider.status != PomodoroStatus.focus) {
      provider.skipBreak();
      return;
    }

    final confirmed = await DialogUtils.showConfirmDialog(
      context: context,
      title: '放弃当前专注',
      content: '确定要放弃本次专注吗？放弃将记录为未完成专注。',
      confirmText: '放弃',
      isDestructive: true,
    );
    if (confirmed == true) {
      await provider.abandon();
    }
  }
}
