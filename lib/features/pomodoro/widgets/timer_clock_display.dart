import 'package:flutter/material.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/features/pomodoro/widgets/flip_clock.dart';
import 'package:provider/provider.dart';

class TimerClockDisplay extends StatelessWidget {
  final int styleIndex;
  final bool isImmersive;
  final Color foregroundColor;
  final Color subForegroundColor;

  const TimerClockDisplay({
    super.key,
    required this.styleIndex,
    required this.isImmersive,
    required this.foregroundColor,
    required this.subForegroundColor,
  });

  // 格式化时间为 分:秒
  String _formatTime(int totalSeconds) {
    final minutes = (totalSeconds / 60).floor().toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PomodoroProvider>();
    final displaySeconds = provider.countUpMode
        ? (provider.totalDuration - provider.duration)
        : provider.duration;

    if (styleIndex == 0) {
      // Style 0: 圆环进度条模式
      return Stack(
        alignment: Alignment.center,
        children: [
          // 圆环背景
          SizedBox(
            width: isImmersive ? 280 : 250,
            height: isImmersive ? 280 : 250,
            child: CircularProgressIndicator(
              value: provider.totalDuration > 0
                  ? provider.duration / provider.totalDuration
                  : 1.0,
              strokeWidth: isImmersive ? 12 : 10,
              backgroundColor: foregroundColor.withValues(alpha: 0.1),
              valueColor: AlwaysStoppedAnimation<Color>(foregroundColor),
            ),
          ),
          // 时间文字与状态
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: provider.toggleCountUpMode,
                behavior: HitTestBehavior.opaque,
                child: Text(
                  _formatTime(displaySeconds),
                  style: TextStyle(
                    fontSize: isImmersive ? 60 : 54,
                    fontWeight: FontWeight.bold,
                    color: foregroundColor,
                    letterSpacing: 2,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                provider.statusText,
                style: TextStyle(
                  fontSize: isImmersive ? 18 : 16,
                  color: subForegroundColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      );
    } else {
      // Style 1: FlipClock 模式
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: provider.toggleCountUpMode,
            behavior: HitTestBehavior.opaque,
            child: FlipClock(
              totalSeconds: displaySeconds,
              style: TextStyle(
                fontSize: isImmersive ? 80 : 64,
                fontWeight: FontWeight.bold,
                color: foregroundColor,
              ),
              backgroundColor: foregroundColor.withValues(alpha: 0.08),
              foregroundColor: foregroundColor,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            provider.statusText,
            style: TextStyle(
              fontSize: isImmersive ? 22 : 18,
              color: subForegroundColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );
    }
  }
}
