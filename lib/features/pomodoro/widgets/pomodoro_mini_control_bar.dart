import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:provider/provider.dart';

class PomodoroMiniControlBar extends StatelessWidget {
  const PomodoroMiniControlBar({super.key});

  // 格式化时间为 分:秒
  String _formatTime(int totalSeconds) {
    final minutes = (totalSeconds / 60).floor().toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PomodoroProvider>();
    final awaiting = provider.awaitingNextPhase;
    final awaitingBreak =
        awaiting &&
        (provider.status == PomodoroStatus.shortBreak ||
            provider.status == PomodoroStatus.longBreak);

    final String title;
    final String subtitle;
    if (awaitingBreak) {
      title = '专注完成';
      subtitle = provider.status == PomodoroStatus.longBreak
          ? '点击开始长休'
          : '点击开始短休';
    } else if (awaiting) {
      title = '休息结束';
      subtitle = '点击开始下一轮专注';
    } else {
      title = provider.activePomodoro != null
          ? provider.activePomodoro!.name
          : (provider.associatedTask != null
                ? provider.associatedTask!.name
                : '普通番茄钟');
      subtitle = provider.statusText;
    }

    return GestureDetector(
      onTap: () {
        context.push('/pomodoro/timer');
      },
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          boxShadow: [
            BoxShadow(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        child: Row(
          children: [
            // 左侧绿色微笑图标
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: context.semanticColors.success.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                awaitingBreak
                    ? Icons.emoji_food_beverage_rounded
                    : Icons.sentiment_satisfied_alt_rounded,
                color: context.semanticColors.success,
                size: 30,
              ),
            ),
            const SizedBox(width: 14),
            // 番茄钟名称与倒计时
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            // 倒计时文字显示
            Text(
              _formatTime(provider.duration),
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(width: 16),
            // 阶段结束时等待用户确认，否则显示播放/暂停控制按钮
            if (awaiting)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                onPressed: provider.start,
                child: Text(
                  awaitingBreak ? '开始休息' : '开始专注',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              )
            else
              GestureDetector(
                onTap: () {
                  if (provider.isRunning && !provider.isPaused) {
                    provider.pause();
                  } else if (provider.isPaused) {
                    provider.resume();
                  } else {
                    provider.start();
                  }
                },
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    provider.isRunning && !provider.isPaused
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    size: 24,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
