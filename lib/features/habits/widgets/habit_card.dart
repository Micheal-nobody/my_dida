import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/icon_constants.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/core/utils/time_formatter.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/widgets/habit_check_in_dialog.dart';

class HabitCard extends StatelessWidget {
  const HabitCard({
    required this.habit,
    required this.onSkip,
    required this.onComplete,
    this.onLongPress,
    super.key,
  });

  final Habit habit;
  final VoidCallback onSkip;
  final VoidCallback onComplete;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final bool isSkipped = habit.isTodaySkipped;
    final colorScheme = Theme.of(context).colorScheme;

    return Dismissible(
      key: Key('habit_${habit.id}'),
      background: Container(
        color: Colors.blue,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.check, color: Colors.white, size: 30),
      ),

      secondaryBackground: Container(
        color: Colors.amber.shade300,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(left: 20),
        child: const Icon(Icons.skip_next, color: Colors.black87, size: 30),
      ),

      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          onComplete();
        } else if (direction == DismissDirection.endToStart) {
          onSkip();
        }
        return false;
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        color: isSkipped
            ? colorScheme.surfaceContainer
            : colorScheme.surfaceContainerLowest,
        child: ListTile(
          leading: Icon(
            IconConstants.getIconByName(habit.icon) ?? Icons.star,
            size: 24,
            color: habit.isTodayCompleted
                ? context.semanticColors.success
                : colorScheme.onSurfaceVariant,
          ),

          title: Text(
            habit.name,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: isSkipped ? colorScheme.onSurfaceVariant : null,
            ),
          ),

          subtitle: isSkipped
              ? Text(
                  '已跳过今天',
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: habit.getTodayProgress,
                      backgroundColor: colorScheme.surfaceContainerHighest,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        habit.isTodayCompleted
                            ? context.semanticColors.success
                            : colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      habit.checkInContext.toProcessString(),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),

          trailing: habit.remindTime != null
              ? Text(
                  TimeFormatter.formatTimeOnly(habit.remindTime!),
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                )
              : const SizedBox.shrink(),

          onTap: isSkipped
              ? null
              : () => HabitCheckInDialog.show(context: context, habit: habit),
          onLongPress: onLongPress,
        ),
      ),
    );
  }
}
