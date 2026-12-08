import 'package:flutter/material.dart';
import 'package:my_dida/core/utils/time_formatter.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/task_schedule_editor.dart';

class DateTimeSelector extends StatelessWidget {
  const DateTimeSelector({
    super.key,
    required this.isHighlight,
    required this.onChanged,
    this.initialTime,
    this.icon = const Icon(
      Icons.calendar_today,
    ),
    this.loadSchedule,
  });

  final Icon icon;
  final bool isHighlight;
  final TaskTime? initialTime;
  final void Function(TaskScheduleEditResult) onChanged;
  final Future<TaskSchedule> Function()? loadSchedule;

  @visibleForTesting
  static String formatInitialTime(TaskTime? time) {
    if (time == null) return '日期与提醒';
    return TimeFormatter.formatTaskDateTimeRange(time.startTime, time.endTime);
  }

  Future<void> showDateTimePicker(BuildContext context) async {
    final schedule = await loadSchedule?.call();
    if (!context.mounted) return;
    final result = await TaskScheduleEditor.show(
      context,
      initialTime: initialTime ?? TaskTime(),
      initialSchedule: schedule,
    );

    if (result != null) {
      onChanged(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => showDateTimePicker(context),
      child: Row(
        children: [
          icon,
          Text(
            formatInitialTime(initialTime),
            style: TextStyle(
              color: isHighlight
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
