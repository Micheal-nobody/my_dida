import 'package:flutter/material.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:provider/provider.dart';

class PomodoroPresetCard extends StatelessWidget {
  final Pomodoro pomodoro;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const PomodoroPresetCard({
    super.key,
    required this.pomodoro,
    required this.onTap,
    required this.onLongPress,
  });

  // 格式化今日累计时间显示 (例如 0m, 4h37m, 25m)
  String _formatTodayMinutes(int minutes) {
    if (minutes <= 0) return '0m';
    if (minutes < 60) return '${minutes}m';
    final hrs = minutes ~/ 60;
    final mins = minutes % 60;
    return '${hrs}h${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PomodoroProvider>();
    final isCurrentActive = provider.activePomodoro?.id == pomodoro.id;
    final isBreak =
        provider.status == PomodoroStatus.shortBreak ||
        provider.status == PomodoroStatus.longBreak;
    // 休息阶段不展示休息进度环，统一显示播放按钮
    final isRunningThis =
        isCurrentActive && provider.isRunning && !provider.isPaused && !isBreak;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Card(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        elevation: 0.5,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.only(bottom: 12.0),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Row(
            children: [
              // 笑脸图标
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.semanticColors.success.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.sentiment_satisfied_alt_rounded,
                  color: context.semanticColors.success,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              // 名字与今日专注时间
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pomodoro.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FutureBuilder<int>(
                      future: provider.getPomodoroTodayMinutes(pomodoro.id),
                      builder: (context, snapshot) {
                        final todayMins = snapshot.data ?? 0;
                        return Text(
                          _formatTodayMinutes(todayMins),
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              // 右侧播放/旋转状态
              GestureDetector(
                onTap: () {
                  if (isBreak) {
                    // 休息阶段点击开始：跳过休息并直接开启该预设的新一轮专注
                    provider
                      ..skipBreak()
                      ..setActivePomodoro(pomodoro)
                      ..start();
                    return;
                  }
                  if (isCurrentActive) {
                    if (provider.isRunning && !provider.isPaused) {
                      provider.pause();
                    } else if (provider.isPaused) {
                      provider.resume();
                    } else {
                      provider.start();
                    }
                  } else {
                    // 激活这个自定义番茄钟并直接启动
                    provider
                      ..setActivePomodoro(pomodoro)
                      ..start();
                  }
                },
                child: isRunningThis
                    ? SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          value: provider.totalDuration > 0
                              ? provider.duration / provider.totalDuration
                              : 1.0,
                          strokeWidth: 4,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Theme.of(context).colorScheme.primary,
                          ),
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.2),
                        ),
                      )
                    : Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: Theme.of(context).colorScheme.primary,
                          size: 22,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
