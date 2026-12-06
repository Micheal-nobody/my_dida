import 'package:flutter/material.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/features/habits/models/check_in_policy.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/models/habit_check_in_record.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/habits/services/habit_week_completion_calculator.dart';
import 'package:my_dida/features/habits/widgets/habit_summary_painters.dart';

class HabitWeekSummarySection extends StatelessWidget {
  const HabitWeekSummarySection({
    required this.allRecords,
    required this.provider,
    super.key,
  });

  final List<HabitCheckInRecord> allRecords;
  final HabitProvider provider;

  @override
  Widget build(BuildContext context) {
    final activeHabits = provider.activeHabits;
    final colorScheme = Theme.of(context).colorScheme;
    final semanticColors = context.semanticColors;

    // 统计本周每一天的完成次数
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final weeklyCompletionRate = HabitWeekCompletionCalculator.calculate(
      weekStart: startOfWeek,
      now: now,
      habits: activeHabits,
      records: allRecords,
    );

    // 本周总打卡次数
    final thisWeekRecords = allRecords
        .where((r) => !r.isSkip && r.checkInTime.isAfter(startOfWeek))
        .length;

    // 习惯本周排行榜
    final Map<int, int> habitCounts = {};
    for (final r in allRecords) {
      if (!r.isSkip && r.checkInTime.isAfter(startOfWeek)) {
        habitCounts[r.habitId] = (habitCounts[r.habitId] ?? 0) + 1;
      }
    }
    final sortedRank = habitCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            color: semanticColors.success.withValues(alpha: 0.12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Text(
                        '本周累计打卡',
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$thisWeekRecords 次',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: semanticColors.success,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Text(
                        '进行中习惯',
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${activeHabits.length} 个',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: semanticColors.success,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            '本周打卡走势图 (打卡达成率)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 140,
            child: CustomPaint(
              size: const Size(double.infinity, 120),
              painter: WeekBarChartPainter(
                rates: weeklyCompletionRate,
                gridColor: colorScheme.surfaceContainerHighest,
                labelColor: colorScheme.onSurfaceVariant,
                successColor: semanticColors.success,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            '本周打卡排行榜',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          if (sortedRank.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  '本周暂无排行榜数据',
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: sortedRank.length,
              itemBuilder: (context, index) {
                final entry = sortedRank[index];
                final habitName = activeHabits
                    .firstWhere(
                      (h) => h.id == entry.key,
                      orElse: () => Habit(
                        name: '已删除习惯',
                        icon: '',
                        remindTime: DateTime.now(),
                        startDate: DateTime.now(),
                        totalCheckInCount: 0,
                        longestContinuousCheckInDays: 0,
                      )..checkInContext = YesNoCheckInContext(),
                    )
                    .name;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: semanticColors.success.withValues(
                      alpha: 0.18,
                    ),
                    child: Text(
                      '${index + 1}',
                      style: TextStyle(color: semanticColors.success),
                    ),
                  ),
                  title: Text(
                    habitName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Text(
                    '本周打卡 ${entry.value} 次',
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
