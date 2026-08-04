import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/habits/services/habit_command_service.dart';
import 'package:my_dida/features/habits/widgets/edit_habit_dialog.dart';
import 'package:my_dida/shared/widgets/dialog_utils.dart';
import 'package:provider/provider.dart';

class HabitManagePage extends StatefulWidget {
  const HabitManagePage({super.key});

  @override
  State<HabitManagePage> createState() => _HabitManagePageState();
}

class _HabitManagePageState extends State<HabitManagePage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('习惯管理'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        actions: [
          TextButton.icon(
            icon: Icon(
              Icons.archive_outlined,
              color: Theme.of(context).colorScheme.onPrimary,
            ),
            label: Text(
              '已归档',
              style: TextStyle(color: Theme.of(context).colorScheme.onPrimary),
            ),
            onPressed: () => context.push('/habits/manage/archived'),
          ),
        ],
      ),
      body: Consumer<HabitProvider>(
        builder: (context, habitProvider, child) {
          final habits = habitProvider.activeHabits;

          final habitCommands = Provider.of<HabitCommandService>(
            context,
            listen: false,
          );

          if (habits.isEmpty) {
            return Center(
              child: Text(
                '没有进行中的习惯',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 16,
                ),
              ),
            );
          }

          return ReorderableListView.builder(
            itemCount: habits.length,
            onReorder: (oldIndex, newIndex) {
              setState(() {
                if (newIndex > oldIndex) {
                  newIndex -= 1;
                }
                final Habit item = habits.removeAt(oldIndex);
                habits.insert(newIndex, item);
                habitCommands.reorderHabits(habits);
              });
            },
            itemBuilder: (context, index) {
              final habit = habits[index];
              return ListTile(
                key: ValueKey('manage_${habit.id}'),
                leading: Icon(
                  Icons.drag_handle,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  habit.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('目标：每日打卡 ${habit.checkInCount} 次'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.edit,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      onPressed: () => EditHabitDialog.show(context, habit),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.archive,
                        color: context.semanticColors.warning,
                      ),
                      onPressed: () async {
                        final confirmed = await DialogUtils.showConfirmDialog(
                          context: context,
                          title: '归档习惯',
                          content: '确定要归档习惯"${habit.name}"吗？归档后将不再显示在今日打卡中。',
                        );
                        if (confirmed == true) {
                          habitCommands.archiveHabit(habit.id);
                        }
                      },
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.delete,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: () async {
                        final confirmed = await DialogUtils.showConfirmDialog(
                          context: context,
                          title: '彻底删除习惯',
                          content: '确定要彻底删除习惯"${habit.name}"吗？这将删除其所有历史打卡统计记录！',
                          isDestructive: true,
                        );
                        if (confirmed == true) {
                          habitCommands.deleteHabit(habit.id);
                        }
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
