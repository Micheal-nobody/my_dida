import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/themes/theme_provider.dart';
import 'package:my_dida/features/tomato/providers/tomato_provider.dart';
import 'package:provider/provider.dart';

class TomatoMiniControlBar extends StatelessWidget {
  const TomatoMiniControlBar({super.key});

  // 格式化时间为 分:秒
  String _formatTime(int totalSeconds) {
    final minutes = (totalSeconds / 60).floor().toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final colorTheme = context.theme;
    final provider = context.watch<TomatoProvider>();

    return GestureDetector(
      onTap: () {
        context.push('/pomodoro/timer');
      },
      child: Container(
        decoration: BoxDecoration(
          color: colorTheme.cardBackground,
          boxShadow: [
            BoxShadow(
              color: colorTheme.textPrimary.withValues(alpha: 0.05),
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
                color: colorTheme.success.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.sentiment_satisfied_alt_rounded,
                color: colorTheme.success,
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
                    provider.activeCustomTomato != null
                        ? provider.activeCustomTomato!.name
                        : (provider.associatedTask != null
                              ? provider.associatedTask!.name
                              : '普通番茄钟'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: colorTheme.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    provider.statusText,
                    style: TextStyle(
                      fontSize: 12,
                      color: colorTheme.textSecondary,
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
                color: colorTheme.textPrimary,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(width: 16),
            // 播放/暂停控制按钮
            GestureDetector(
              onTap: () {
                if (provider.isRunning && !provider.isPaused) {
                  provider.pause();
                } else {
                  if (provider.isPaused) {
                    provider.resume();
                  } else {
                    provider.start();
                  }
                }
              },
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colorTheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  provider.isRunning && !provider.isPaused
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  color: colorTheme.primary,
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
