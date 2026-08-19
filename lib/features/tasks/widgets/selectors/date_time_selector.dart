import 'package:flutter/material.dart';
import 'package:my_dida/core/utils/time_formatter.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/task_schedule_editor.dart';
import 'package:provider/provider.dart';

class DateTimeSelector extends StatelessWidget {
  const DateTimeSelector({
    super.key,
    required this.isHighlight,
    required this.onChanged,
    this.initialTime,
    this.icon,
  });

  final Icon? icon;
  final bool isHighlight;
  final TaskTime? initialTime;
  final void Function(TaskScheduleEditResult) onChanged;

  @visibleForTesting
  static String formatInitialTime(TaskTime? time) {
    if (time == null) return '日期与提醒';
    final domain = TaskTimeDomain();
    final start = time.mode == TaskTimeMode.fixed && time.startTime != null
        ? domain.utcToWall(time.startTime!, time.timezone)
        : time.startTime;
    final end = time.mode == TaskTimeMode.fixed && time.endTime != null
        ? domain.utcToWall(time.endTime!, time.timezone)
        : time.endTime;
    return TimeFormatter.formatTaskDateTimeRange(start, end);
  }

  Future<void> showDateTimePicker(BuildContext context) async {
    final defaultTimezone = await context
        .read<SidebarConfigProvider>()
        .resolveDefaultTaskTimezone();
    if (!context.mounted) return;
    final result = await TaskScheduleEditor.show(
      context,
      initialTime: initialTime ?? TaskTime(timezone: defaultTimezone),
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
          if (icon != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [const SizedBox(width: 15), icon!],
            )
          else
            const SizedBox.shrink(),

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

    // return Align(
    //   alignment: Alignment.centerLeft,
    //   child: TextButton.icon(
    //     style: TextButton.styleFrom(
    //       minimumSize: Size.zero,
    //       tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    //     ),
    //     icon: icon,
    //     label: Text(
    //       TimeFormatter.formatTaskDateTimeRange(
    //         initialTime?.startTime,
    //         initialTime?.endTime,
    //       ),
    //       style: TextStyle(
    //         color: isHighlight
    //             ? Theme.of(context).colorScheme.primary
    //             : Theme.of(context).colorScheme.onSurfaceVariant,
    //         fontSize: 13,
    //         fontWeight: FontWeight.w500,
    //       ),
    //     ),
    //     onPressed: () => showDateTimePicker(context),
    //   ),
    // );
  }
}
