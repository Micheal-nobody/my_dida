import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/icon_constants.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/features/habits/models/check_in_policy.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/habits/services/habit_command_service.dart';
import 'package:my_dida/shared/widgets/numeric_stepper.dart';
import 'package:provider/provider.dart';

/// 习惯打卡对话框
///
/// 封装了习惯打卡的完整逻辑，包含滑动动画、进度显示和撤销操作。
/// 通过 [accentColor] 参数控制主题色。
class HabitCheckInDialog extends StatefulWidget {
  const HabitCheckInDialog({required this.habit, this.accentColor, super.key});

  final Habit habit;
  final Color? accentColor;

  /// 显示习惯打卡对话框
  static Future<void> show({
    required BuildContext context,
    required Habit habit,
    Color? accentColor,
    VoidCallback? onUpdated,
  }) async {
    await showDialog(
      context: context,
      builder: (context) => HabitCheckInDialog(
        habit: habit,
        accentColor: Theme.of(context).colorScheme.primary,
      ),
    );

    onUpdated?.call();
  }

  @override
  State<HabitCheckInDialog> createState() => _HabitCheckInDialogState();
}

class _HabitCheckInDialogState extends State<HabitCheckInDialog>
    with TickerProviderStateMixin {
  late AnimationController _slideController;
  late Animation<double> _slideAnimation;
  bool _isCheckedIn = false;
  final TextEditingController _inputController = TextEditingController();
  String? _inputError;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _slideAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeInOut),
    );

    _inputController.text = '1';
  }

  @override
  void dispose() {
    _slideController.dispose();
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Consumer2<HabitProvider, HabitCommandService>(
        builder: (context, habitProvider, habitCommands, child) {
          final habit = widget.habit;
          final checkInContext = habit.checkInContext;
          final isCompleted = habit.isTodayCompleted;
          final progress = habit.getTodayProgress;

          final colorScheme = Theme.of(context).colorScheme;
          final accentColor =
              widget.accentColor ?? Theme.of(context).colorScheme.primary;

          return AlertDialog(
            title: Row(
              children: [
                Icon(
                  IconConstants.getIconByName(habit.icon) ?? Icons.star,
                  color: isCompleted
                      ? context.semanticColors.success
                      : accentColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(habit.name, style: const TextStyle(fontSize: 18)),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 进度显示
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '今日进度',
                        style: TextStyle(
                          fontSize: 14,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: progress,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isCompleted
                              ? context.semanticColors.success
                              : accentColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        checkInContext.toProcessString(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 滑动按钮
                if (!isCompleted) ...[
                  if (checkInContext is CountCheckInContext) ...[
                    NumericStepper(
                      controller: _inputController,
                      label: checkInContext.unit,
                      errorText: _inputError,
                      onChanged: (_) {
                        if (_inputError != null) {
                          setState(() => _inputError = null);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    '向右滑动完成打卡',
                    style: TextStyle(
                      fontSize: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSlideButton(accentColor, habitCommands),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.semanticColors.success.withValues(
                        alpha: 0.12,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: context.semanticColors.success,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle,
                          color: context.semanticColors.success,
                          size: 24,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '今日已完成！',
                          style: TextStyle(
                            color: context.semanticColors.success,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('关闭'),
              ),
            ],
          );
        },
      );

  Widget _buildSlideButton(
    Color accentColor,
    HabitCommandService habitCommands,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      height: 60,
      width: 250,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Stack(
        children: [
          // 背景轨道
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          ),

          // 已滑过的进度
          AnimatedBuilder(
            animation: _slideAnimation,
            builder: (context, child) {
              final double progressWidth = (_slideAnimation.value * 200 + 50)
                  .clamp(0.0, 250.0);
              return Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: Container(
                  width: progressWidth,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
              );
            },
          ),

          // 滑动按钮
          AnimatedBuilder(
            animation: _slideAnimation,
            builder: (context, child) => Positioned(
              left: _slideAnimation.value * 200,
              top: 5,
              child: GestureDetector(
                onPanUpdate: (details) {
                  final progress = details.localPosition.dx / 200;
                  _slideController.value = progress.clamp(0.0, 1.0);
                },
                onPanEnd: (details) {
                  if (_slideController.value > 0.8) {
                    final value = int.tryParse(_inputController.text);
                    if (value == null || value <= 0) {
                      setState(() => _inputError = '请输入大于 0 的整数');
                      _slideController.reverse();
                      return;
                    }
                    _slideController.forward().then((_) async {
                      await habitCommands.checkIn(widget.habit, value: value);
                      setState(() {
                        _isCheckedIn = true;
                      });
                      Future.delayed(const Duration(seconds: 1), () {
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                      });
                    });
                  } else {
                    _slideController.reverse();
                  }
                },
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.arrow_forward,
                    color: colorScheme.onPrimary,
                  ),
                ),
              ),
            ),
          ),

          // 文字提示
          Center(
            child: Text(
              _isCheckedIn ? '完成！' : '滑动打卡',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
