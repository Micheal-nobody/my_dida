import 'package:flutter/material.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:provider/provider.dart';

class DynamicPomodoroIcon extends StatelessWidget {
  const DynamicPomodoroIcon({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<PomodoroProvider>(
      builder: (context, pomodoroProvider, child) {
        final isRunning =
            pomodoroProvider.isRunning &&
            !pomodoroProvider.isPaused &&
            pomodoroProvider.status != PomodoroStatus.idle;
        return isRunning
            ? Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      value: pomodoroProvider.totalDuration > 0
                          ? (1 -
                                pomodoroProvider.duration /
                                    pomodoroProvider.totalDuration)
                          : 0.0,
                      strokeWidth: 4,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              )
            : const Icon(Icons.timer_outlined);
      },
    );
  }
}
