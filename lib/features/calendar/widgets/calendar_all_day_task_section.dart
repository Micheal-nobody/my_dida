import 'package:flutter/material.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/calendar/models/calendar_page_state.dart';
import 'package:my_dida/features/calendar/models/task_calendar_view_data.dart';
import 'package:my_dida/features/calendar/providers/calendar_page_provider.dart';
import 'package:my_dida/features/calendar/widgets/calendar_entry_widgets.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_command_service.dart';
import 'package:provider/provider.dart';

class CalendarAllDayTaskSection extends StatefulWidget {
  const CalendarAllDayTaskSection({super.key});

  @override
  State<CalendarAllDayTaskSection> createState() =>
      _CalendarAllDayTaskSectionState();
}

class _CalendarAllDayTaskSectionState extends State<CalendarAllDayTaskSection> {
  Offset? _lastDragPosition;
  final GlobalKey _containerKey = GlobalKey();
  static const double _allDayEntryHeight = 28.0;

  double _calculateDynamicHeight(
    List<DateTime> visibleDates,
    Map<DateTime, CalendarDayData> days,
    int crossDayLaneCount,
  ) {
    var maxDayItems = 0;

    for (final date in visibleDates) {
      final normalizedDate = DateTime(date.year, date.month, date.day);
      final day = days[normalizedDate] ?? CalendarDayData();
      final count = day.allDayTasks.length + day.allDayHabits.length;
      if (count > maxDayItems) maxDayItems = count;
    }

    final maxItems = crossDayLaneCount + maxDayItems;
    if (maxItems == 0) {
      return 0;
    }

    final displayedCount = maxItems.clamp(0, 6);
    const itemHeight = 28.0;
    const padding = 16.0;
    return displayedCount * itemHeight + padding;
  }

  double _getDateColumnWidth(double availableWidth, int visibleDatesCount) =>
      availableWidth / visibleDatesCount;

  List<Widget> _renderCrossDayTasks(
    double availableWidth,
    List<DateTime> visibleDates,
    List<CalendarCrossDayTaskLayout> crossDayLayout,
  ) => crossDayLayout.map((item) {
    return _buildCrossDayTask(item, availableWidth, visibleDates);
  }).toList();

  Widget _buildCrossDayTask(
    CalendarCrossDayTaskLayout item,
    double availableWidth,
    List<DateTime> visibleDates,
  ) {
    final dateColumnWidth = _getDateColumnWidth(
      availableWidth,
      visibleDates.length,
    );
    final leftPosition = item.startColumn * dateColumnWidth;
    final taskWidth = (item.endColumn - item.startColumn + 1) * dateColumnWidth;

    return CalendarAllDayTaskEntry(
      task: item.task,
      columnWidth: taskWidth,
      width: taskWidth,
      left: leftPosition,
      stackIndex: item.lane,
      isCrossDay: true,
      entryHeight: _allDayEntryHeight,
    );
  }

  DateTime _calculateTargetDate(
    Offset globalPosition,
    List<DateTime> visibleDates,
  ) {
    final renderBox =
        _containerKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) {
      return visibleDates.first;
    }

    final localPosition = renderBox.globalToLocal(globalPosition);
    final dateColumnWidth = renderBox.size.width / visibleDates.length;
    final relativeX = localPosition.dx;
    final columnIndex = (relativeX / dateColumnWidth).floor().clamp(
      0,
      visibleDates.length - 1,
    );
    return visibleDates[columnIndex];
  }

  @override
  Widget build(BuildContext context) {
    final calendarProvider = context.watch<CalendarPageProvider>();
    final state = calendarProvider.state;
    final visibleDates = state.visibleDates;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final dateColumnWidth = _getDateColumnWidth(
          availableWidth,
          visibleDates.length,
        );

        return DragTarget<Task>(
          onMove: (details) {
            _lastDragPosition = details.offset;
          },
          onAcceptWithDetails: (details) async {
            if (_lastDragPosition == null) {
              return;
            }

            final targetDate = _calculateTargetDate(
              _lastDragPosition!,
              visibleDates,
            );
            final newTime = DateTime(
              targetDate.year,
              targetDate.month,
              targetDate.day,
            );
            final task = details.data;
            final old = TaskSchedule.fromTask(task);
            final nextTime = task.time.scheduleKind == TaskScheduleKind.range
                ? TaskTime(
                    startTime: newTime,
                    endTime: newTime.add(
                      task.time.endTime!.difference(task.time.startTime!),
                    ),
                    timezone: task.time.timezone,
                    isAllDay: true,
                  )
                : TaskTime(
                    endTime: newTime,
                    timezone: task.time.timezone,
                    isAllDay: true,
                  );
            final mutation = await context
                .read<TaskCommandService>()
                .applyTaskSchedule(
                  task,
                  old.copyWith(
                    time: nextTime,
                    notificationEnabled: task.isAllDay
                        ? old.notificationEnabled
                        : false,
                    reminderOffsets: const [],
                    allDayReminders: task.isAllDay
                        ? old.allDayReminders
                        : const [],
                  ),
                );
            for (final warning in mutation.warnings) {
              getIt<AppMessageService>().showWarning(warning.message);
            }
          },
          onWillAcceptWithDetails: (details) => true,
          builder: (context, candidateData, rejectedData) {
            final dynamicHeight = _calculateDynamicHeight(
              visibleDates,
              state.days,
              state.crossDayLaneCount,
            );
            if (dynamicHeight == 0 && candidateData.isEmpty) {
              return const SizedBox.shrink();
            }

            return AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: Container(
                key: _containerKey,
                height: dynamicHeight,
                decoration: BoxDecoration(
                  color: candidateData.isNotEmpty
                      ? Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: 0.1)
                      : Colors.transparent,
                  border: Border(
                    bottom: BorderSide(
                      color: candidateData.isNotEmpty
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(
                              context,
                            ).colorScheme.outlineVariant.withValues(alpha: 0.3),
                      width: candidateData.isNotEmpty ? 2.0 : 1.0,
                    ),
                  ),
                ),
                child: Stack(
                  children: [
                    ..._renderCrossDayTasks(
                      availableWidth,
                      visibleDates,
                      state.crossDayLayout,
                    ),
                    Row(
                      children: visibleDates.map((date) {
                        final normalizedDate = DateTime(
                          date.year,
                          date.month,
                          date.day,
                        );
                        final day =
                            state.days[normalizedDate] ?? CalendarDayData();
                        final noTimeTasks = day.allDayTasks;
                        final noTimeHabits = day.allDayHabits;
                        final crossDayTaskCount = state.crossDayLaneCount;
                        final availableSlots = (6 - crossDayTaskCount).clamp(
                          0,
                          6,
                        );
                        final displayedTasks = noTimeTasks
                            .take(availableSlots)
                            .toList();
                        final displayedHabits = noTimeHabits
                            .take(availableSlots - displayedTasks.length)
                            .toList();

                        return Expanded(
                          child: Container(
                            height: dynamicHeight,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 8,
                            ),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final availableHeight = constraints.maxHeight;
                                return ClipRect(
                                  child: Stack(
                                    children: [
                                      ...displayedTasks.asMap().entries.map(
                                        (entry) => CalendarAllDayTaskEntry(
                                          task: entry.value,
                                          columnWidth: dateColumnWidth - 8,
                                          stackIndex:
                                              crossDayTaskCount + entry.key,
                                          isCrossDay: false,
                                          entryHeight: _allDayEntryHeight,
                                        ),
                                      ),
                                      ...displayedHabits.asMap().entries.map(
                                        (entry) => CalendarAllDayHabitEntry(
                                          habit: entry.value,
                                          columnWidth: dateColumnWidth - 8,
                                          stackIndex:
                                              crossDayTaskCount +
                                              displayedTasks.length +
                                              entry.key,
                                          availableHeight: availableHeight,
                                          entryHeight: _allDayEntryHeight,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
