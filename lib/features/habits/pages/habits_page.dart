import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/features/habits/models/check_in_policy.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/habits/services/habit_command_service.dart';
import 'package:my_dida/features/habits/widgets/habit_card.dart';
import 'package:my_dida/features/habits/widgets/habit_check_in_dialog.dart';
import 'package:my_dida/features/habits/widgets/habit_form_dialog.dart';
import 'package:my_dida/features/habits/widgets/habit_visible_range_dialog.dart';
import 'package:provider/provider.dart';

class HabitsPage extends StatefulWidget {
  const HabitsPage({super.key});

  @override
  State<HabitsPage> createState() => _HabitsPageState();
}

class _HabitsPageState extends State<HabitsPage> {
  Future<void> _skipHabit(Habit habit) async {
    if (habit.isTodaySkipped) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('跳过今天'),
        content: const Text('确定要跳过今天的习惯吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final habitCommands = Provider.of<HabitCommandService>(
        context,
        listen: false,
      );
      await habitCommands.skipToday(habit);
    }
  }

  void _showHabitMenu(Habit habit) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!habit.isTodaySkipped)
              ListTile(
                leading: const Icon(Icons.skip_next),
                title: const Text('跳过今天'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _skipHabit(habit);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(
          '习惯',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 20,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.bar_chart,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            onPressed: () => context.push('/habits/summary'),
          ),
          IconButton(
            icon: Icon(
              Icons.settings,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            onPressed: () => context.push('/habits/manage'),
          ),
          IconButton(
            icon: Icon(
              Icons.filter_alt,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            onPressed: () => HabitVisibleRangeDialog.show(context),
          ),
        ],
      ),

      body: Consumer<HabitProvider>(
        builder: (context, habitProvider, child) {
          final habits = habitProvider.habits;

          final habitCommands = Provider.of<HabitCommandService>(
            context,
            listen: false,
          );

          if (habits.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.star_outline,
                    size: 80,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '还没有创建任何习惯',
                    style: TextStyle(
                      fontSize: 18,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '点击右下角的 + 按钮创建第一个习惯吧！',
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            itemCount: habits.length,
            itemBuilder: (context, index) {
              final habit = habits[index];
              return HabitCard(
                habit: habit,
                onSkip: () => _skipHabit(habit),
                onLongPress: () => _showHabitMenu(habit),
                onComplete: () async {
                  if (habit.isTodayCompleted || habit.isTodaySkipped) {
                    return;
                  }
                  if (habit.checkInType == CheckInType.count) {
                    await HabitCheckInDialog.show(
                      context: context,
                      habit: habit,
                    );
                    return;
                  }
                  await habitCommands.checkIn(habit);
                },
              );
            },
          );
        },
      ),

      floatingActionButton: FloatingActionButton(
        shape: const CircleBorder(),
        child: const Icon(Icons.add),
        onPressed: () {
          HabitFormDialog.show(context);
        },
      ),
    );
  }
}
