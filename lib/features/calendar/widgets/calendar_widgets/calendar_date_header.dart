import 'package:flutter/material.dart';
import 'package:my_dida/core/utils/time_utils.dart';
import 'package:my_dida/features/calendar/models/calendar_page_state.dart';

class CalendarDateHeader extends StatefulWidget {
  const CalendarDateHeader({
    required this.selectedDate,
    required this.onDateSelected,
    required this.dateRange,
    super.key,
    this.days = const {},
  });

  final DateTime selectedDate;
  final Function(DateTime) onDateSelected;
  final int dateRange; // 3 for 3-day view, 7 for 7-day view
  final Map<DateTime, CalendarDayData> days;

  @override
  State<CalendarDateHeader> createState() => _CalendarDateHeaderState();
}

class _CalendarDateHeaderState extends State<CalendarDateHeader> {
  @override
  Widget build(BuildContext context) {
    // 构建日期序列：选中的前一天 -> 当前选中 -> 选中+1 -> ... -> 选中+(dateRange-1)
    final List<DateTime> dates = [];
    for (int i = -1; i < widget.dateRange; i++) {
      dates.add(widget.selectedDate.add(Duration(days: i)));
    }
    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          // 日期列
          ...dates.map((date) {
            final bool isSelected = date.isSameDay(widget.selectedDate);
            final String weekday = _getWeekdayName(date.weekday);

            return Expanded(
              child: GestureDetector(
                onTap: () {
                  widget.onDateSelected(date);
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      weekday,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Stack(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Theme.of(context).colorScheme.primary
                                : Colors.transparent,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              '${date.day}',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isSelected
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // 获取星期名称
  String _getWeekdayName(int weekday) {
    switch (weekday) {
      case 1:
        return '一';
      case 2:
        return '二';
      case 3:
        return '三';
      case 4:
        return '四';
      case 5:
        return '五';
      case 6:
        return '六';
      case 7:
        return '日';
      default:
        return '';
    }
  }
}
