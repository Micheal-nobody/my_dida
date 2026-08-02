import 'package:flutter/material.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:provider/provider.dart';

class TimerQuickPresets extends StatelessWidget {
  final Color foregroundColor;
  final Color buttonBgColor;
  final Color buttonTextColor;

  const TimerQuickPresets({
    super.key,
    required this.foregroundColor,
    required this.buttonBgColor,
    required this.buttonTextColor,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PomodoroProvider>();

    return Column(
      children: [
        if (!provider.isRunning)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildQuickSetButton(
                context,
                '专注',
                buttonBgColor,
                buttonTextColor,
                () {
                  provider
                    ..setActivePomodoro(null)
                    ..selectFocus();
                },
              ),
              const SizedBox(width: 12),
              _buildQuickSetButton(
                context,
                '短休',
                buttonBgColor,
                buttonTextColor,
                provider.selectShortBreak,
              ),
              const SizedBox(width: 12),
              _buildQuickSetButton(
                context,
                '长休',
                buttonBgColor,
                buttonTextColor,
                provider.selectLongBreak,
              ),
            ],
          ),
        const SizedBox(height: 20),
        // 番茄数点点 (例如 4 个周期小点)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(provider.longBreakInterval, (index) {
            final isCompleted = index < provider.completedPomodoroCount;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 4.0),
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isCompleted
                    ? foregroundColor
                    : foregroundColor.withValues(alpha: 0.25),
                border: Border.all(color: foregroundColor, width: 1.5),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildQuickSetButton(
    BuildContext context,
    String label,
    Color buttonBgColor,
    Color buttonTextColor,
    VoidCallback onTap,
  ) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: buttonBgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: buttonTextColor,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  );
}
