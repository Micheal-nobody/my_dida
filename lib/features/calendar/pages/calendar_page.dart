import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:my_dida/features/calendar/models/calendar_page_config.dart';
import 'package:my_dida/features/calendar/providers/calendar_page_provider.dart';
import 'package:my_dida/features/calendar/widgets/calendar_all_day_task_section.dart';
import 'package:my_dida/features/calendar/widgets/calendar_entry_widgets.dart';
import 'package:my_dida/features/calendar/widgets/calendar_visible_range_dialog.dart';
import 'package:my_dida/features/calendar/widgets/calendar_widgets/calendar_date_header.dart';
import 'package:my_dida/features/calendar/widgets/calendar_widgets/calendar_scrollable_content.dart';
import 'package:my_dida/features/calendar/widgets/calendar_widgets/calendar_task_list_bottom.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/add_task_bottom_sheet.dart';
import 'package:my_dida/shared/widgets/datetime/calendar_grid.dart';
import 'package:my_dida/shared/widgets/datetime/custom_date_picker_dialog.dart';
import 'package:my_dida/shared/widgets/datetime/time_axis_column.dart';
import 'package:provider/provider.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  static const double _timeAxisWidth = 60.0;
  static const double _timeAxisGap = 8.0;

  DateTime? _dragPreviewTime;
  double _timeContentScrollOffset = 0;

  void _showDatePicker(DateTime selectedDate, CalendarPageProvider provider) {
    showDialog(
      context: context,
      builder: (context) => CustomDatePickerDialog(
        selectedDate: selectedDate,
        onDateSelected: provider.setSelectedDate,
      ),
    );
  }

  List<Task> _getSelectedDateTasks(
    DateTime selectedDate,
    CalendarPageProvider provider,
  ) => provider.state.day(selectedDate).allTasks;

  Widget _buildCalendarDay(
    BuildContext context,
    DateTime date,
    bool isSelected,
  ) {
    final provider = Provider.of<CalendarPageProvider>(context, listen: false);
    final day = provider.state.day(date);

    return CalendarGridDay(
      date: date,
      isSelected: isSelected,
      tasks: day.timedTasks,
      allDayTasks: day.allDayTasks,
    );
  }

  void _handleDragPreviewChanged(DateTime? previewTime) {
    if (_dragPreviewTime == previewTime) {
      return;
    }

    setState(() {
      _dragPreviewTime = previewTime;
    });
  }

  void _handleTimeContentScrollOffsetChanged(double offset) {
    if ((_timeContentScrollOffset - offset).abs() < 0.5) {
      return;
    }

    setState(() {
      _timeContentScrollOffset = offset;
    });
  }

  @override
  Widget build(BuildContext context) {
    final calendarPageProvider = Provider.of<CalendarPageProvider>(context);
    final state = calendarPageProvider.state;
    final config = state.config;
    final selectedDate = state.selectedDate;

      const viewMode_icon_map = {
        CalendarViewMode.month: Icons.view_module,
        CalendarViewMode.week: Icons.view_week,
        CalendarViewMode.threeDay: Icons.view_day,
      };


    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        title: GestureDetector(
          onTap: () => _showDatePicker(selectedDate, calendarPageProvider),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                DateFormat('yyyy年M月').format(selectedDate),
                style: TextStyle(
                  fontSize: 20,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              Icon(
                Icons.arrow_drop_down,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
        elevation: 0,
        bottom: state.isLoading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
        actions: [
          if (state.error != null)
            IconButton(
              tooltip: '日历数据加载失败，点击重试',
              icon: Icon(
                Icons.error_outline,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              onPressed: calendarPageProvider.loadCalendarData,
            ),
          IconButton(
            tooltip: '刷新',
            icon: Icon(
              Icons.refresh,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            onPressed: calendarPageProvider.loadCalendarData,
          ),
          IconButton(
            tooltip: '视图模式',
            icon: Icon(
              viewMode_icon_map[config.viewMode]!,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                builder: (context) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          '切换日历视图',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.view_module,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        title: const Text('月视图'),
                        trailing: config.viewMode == CalendarViewMode.month
                            ? Icon(
                                Icons.check,
                                color: Theme.of(context).colorScheme.primary,
                              )
                            : null,
                        onTap: () {
                          calendarPageProvider.updateConfig(
                            viewMode: CalendarViewMode.month,
                          );
                          Navigator.pop(context);
                        },
                      ),
                      ListTile(
                        leading: Icon(
                          Icons.view_week,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        title: const Text('周视图 (7天)'),
                        trailing: config.viewMode == CalendarViewMode.week
                            ? Icon(
                                Icons.check,
                                color: Theme.of(context).colorScheme.primary,
                              )
                            : null,
                        onTap: () {
                          calendarPageProvider.updateConfig(
                            viewMode: CalendarViewMode.week,
                          );
                          Navigator.pop(context);
                        },
                      ),
                      ListTile(
                        leading: Icon(
                          Icons.view_day,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        title: const Text('3天视图'),
                        trailing: config.viewMode == CalendarViewMode.threeDay
                            ? Icon(
                                Icons.check,
                                color: Theme.of(context).colorScheme.primary,
                              )
                            : null,
                        onTap: () {
                          calendarPageProvider.updateConfig(
                            viewMode: CalendarViewMode.threeDay,
                          );
                          Navigator.pop(context);
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            onSelected: (value) {
              if (value == 'visible_range') {
                CalendarVisibleRangeDialog.show(context);
              } else if (value == 'show_completed') {
                calendarPageProvider.updateConfig(
                  showCompletedTasks: !config.showCompletedTasks,
                );
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'visible_range',
                child: Row(
                  children: [
                    Icon(
                      Icons.filter_list,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    const Text('显示范围'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'show_completed',
                child: Row(
                  children: [
                    Icon(
                      config.showCompletedTasks
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    const Text('显示已完成任务'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: config.viewMode == CalendarViewMode.month
          ? Column(
              children: [
                CalendarGrid(
                  selectedDate: selectedDate,
                  showHeader: false,
                  onDateSelected: calendarPageProvider.setSelectedDate,
                  dayBuilder: _buildCalendarDay,
                ),
                Expanded(
                  child: CalendarTaskListBottom(
                    selectedDate: selectedDate,
                    tasks: _getSelectedDateTasks(
                      selectedDate,
                      calendarPageProvider,
                    ),
                  ),
                ),
              ],
            )
          : Column(
              children: [
                CalendarDateHeader(
                  selectedDate: selectedDate,
                  dateRange: config.viewMode == CalendarViewMode.week ? 7 : 3,
                  days: state.days,
                  onDateSelected: calendarPageProvider.setSelectedDate,
                ),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: _timeAxisWidth),
                    SizedBox(width: _timeAxisGap),
                    Expanded(child: CalendarAllDayTaskSection()),
                  ],
                ),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: _timeAxisWidth,
                        child: ClipRect(
                          child: IgnorePointer(
                            child: Transform.translate(
                              offset: Offset(0, -_timeContentScrollOffset),
                              child: OverflowBox(
                                minHeight: 0.0,
                                maxHeight: 24 * 60.0,
                                alignment: Alignment.topCenter,
                                child: TimeAxisColumn(
                                  previewTime: _dragPreviewTime,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: _timeAxisGap),
                      Expanded(
                        child: CalendarScrollableContent(
                          timeAreaHeight: 24 * 60.0,
                          onDragPreviewChanged: _handleDragPreviewChanged,
                          onScrollOffsetChanged:
                              _handleTimeContentScrollOffsetChanged,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Theme.of(context).colorScheme.primary,
        shape: const CircleBorder(),
        child: Icon(Icons.add, color: Theme.of(context).colorScheme.onPrimary),
        onPressed: () {
          AddTaskBottomSheet.show(
            context: context,
            initTask: Task(
              name: '',
              initialTime: TaskTime(startTime: selectedDate, isAllDay: true),
            ),
          );
        },
      ),
    );
  }
}
