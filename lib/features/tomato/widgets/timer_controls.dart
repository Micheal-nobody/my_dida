import 'package:flutter/material.dart';
import 'package:my_dida/core/themes/theme_provider.dart';
import 'package:my_dida/features/tomato/providers/tomato_provider.dart';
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
    final provider = context.watch<TomatoProvider>();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (!provider.isRunning) ...[
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: isWhiteMode
                  ? Colors.grey.shade200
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
            label: const Text(
              '开始专注',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ] else ...[
          if (provider.isPaused) ...[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: isWhiteMode
                    ? Colors.grey.shade200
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
              backgroundColor: context.theme.error,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
              elevation: 0,
            ),
            onPressed: () => _confirmAbandon(context, provider),
            icon: const Icon(Icons.stop_rounded),
            label: Text(provider.status == TomatoStatus.focus ? '放弃' : '跳过'),
          ),
        ],
      ],
    );
  }

  Future<void> _confirmAbandon(
    BuildContext context,
    TomatoProvider provider,
  ) async {
    if (provider.status != TomatoStatus.focus) {
      provider.skipBreak();
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('放弃当前专注'),
        content: const Text('确定要放弃本次专注吗？放弃将记录为未完成专注。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.theme.deleteButton,
            ),
            child: const Text('放弃'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.abandon();
    }
  }
}
