import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/core/utils/time_formatter.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/habits/services/habit_command_service.dart';
import 'package:my_dida/shared/widgets/dialog_utils.dart';
import 'package:provider/provider.dart';

class HabitArchivedPage extends StatelessWidget {
  const HabitArchivedPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('已归档的习惯'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
      ),
      body: Consumer2<HabitProvider,HabitCommandService>(
        builder: (context, habitProvider,habitCommands, child) {
          final habits = habitProvider.archivedHabits;

          if (habits.isEmpty) {
            return Center(
              child: Text(
                '没有已归档的习惯',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 16,
                ),
              ),
            );
          }

          return ListView.builder(
            itemCount: habits.length,
            itemBuilder: (context, index) {
              final habit = habits[index];
              return ListTile(
                title: Text(
                  habit.name,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
                subtitle: Text(
                  '开始日期：${DateFormat('yyyy-MM-dd').format(habit.startDate)}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.unarchive,
                        color: context.semanticColors.success,
                      ),
                      onPressed: () async {
                        final confirmed = await DialogUtils.showConfirmDialog(
                          context: context,
                          title: '恢复习惯',
                          content: '确定要恢复习惯"${habit.name}"吗？恢复后将重新进入主打卡列表中。',
                        );
                        if (confirmed == true) {
                          await habitCommands.unarchiveHabit(habit.id);
                        }
                      },
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.delete_forever,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: () async {
                        final confirmed = await DialogUtils.showConfirmDialog(
                          context: context,
                          title: '彻底删除归档习惯',
                          content: '确定要彻底删除已归档的习惯"${habit.name}"吗？所有历史数据都会消失！',
                          isDestructive: true,
                        );
                        if (confirmed == true) {
                          await habitCommands.deleteHabit(habit.id);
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
