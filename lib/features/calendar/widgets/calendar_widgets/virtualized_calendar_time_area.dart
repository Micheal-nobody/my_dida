import 'package:flutter/material.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/calendar/models/calendar_page_state.dart';
import 'package:my_dida/features/calendar/providers/calendar_page_provider.dart';
import 'package:my_dida/features/calendar/widgets/calendar_entry_widgets.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';
import 'package:my_dida/features/tasks/services/task_schedule_service.dart';
import 'package:provider/provider.dart';

/// Virtualized calendar_page time area that only renders visible hours for better performance
class VirtualizedCalendarTimeArea extends StatefulWidget {
  const VirtualizedCalendarTimeArea({
    required this.onDragPreviewChanged,
    required this.timeAreaHeight,
    super.key,
  });

  final ValueChanged<DateTime?> onDragPreviewChanged;
  final double timeAreaHeight;

  @override
  State<VirtualizedCalendarTimeArea> createState() =>
      _VirtualizedCalendarTimeAreaState();
}

class _VirtualizedCalendarTimeAreaState
    extends State<VirtualizedCalendarTimeArea> {
  final GlobalKey _containerKey = GlobalKey();

  static const int _snapGranularityMinutes = 15;
  DateTime? _dragPreviewTime;
  final TaskScheduleDomain _scheduleDomain = TaskScheduleDomain();

  double get _hourHeight => widget.timeAreaHeight / 24;

  @override
  void dispose() {
    widget.onDragPreviewChanged(null);
    super.dispose();
  }

  double _getDateColumnWidth(double availableWidth, int visibleDatesCount) =>
      availableWidth / visibleDatesCount;

  DateTime _calculateTimeFromPosition(
    Offset globalPosition,
    DateTime targetDate,
  ) {
    final renderBox =
        _containerKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) {
      return targetDate;
    }

    final localPosition = renderBox.globalToLocal(globalPosition);
    final relativeY = localPosition.dy.clamp(0.0, widget.timeAreaHeight);

    const totalMinutes = 24 * 60;
    final mappedMinutes = ((relativeY / widget.timeAreaHeight) * totalMinutes)
        .round();

    final snappedMinutes =
        ((mappedMinutes / _snapGranularityMinutes).round() *
                _snapGranularityMinutes)
            .clamp(0, totalMinutes - 1);

    final hour = snappedMinutes ~/ 60;
    final minute = snappedMinutes % 60;

    return DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      hour,
      minute,
    );
  }

  DateTime _calculateTargetDate(Offset position, List<DateTime> visibleDates) {
    final renderBox =
        _containerKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) {
      return visibleDates.first;
    }

    final localPosition = renderBox.globalToLocal(position);
    final dateColumnWidth = renderBox.size.width / visibleDates.length;
    final relativeX = localPosition.dx;
    final columnIndex = (relativeX / dateColumnWidth).floor().clamp(
      0,
      visibleDates.length - 1,
    );
    return visibleDates[columnIndex];
  }

  void _updateDragPreview(Offset globalPosition, List<DateTime> visibleDates) {
    final targetDate = _calculateTargetDate(globalPosition, visibleDates);
    final previewTime = _calculateTimeFromPosition(globalPosition, targetDate);
    if (_dragPreviewTime == previewTime) {
      return;
    }

    setState(() {
      _dragPreviewTime = previewTime;
    });
    widget.onDragPreviewChanged(previewTime);
  }

  void _clearDragPreview() {
    if (_dragPreviewTime == null) {
      return;
    }
    setState(() {
      _dragPreviewTime = null;
    });
    widget.onDragPreviewChanged(null);
  }

  @override
  Widget build(BuildContext context) {
    final calendarProvider = context.watch<CalendarPageProvider>();
    final state = calendarProvider.state;
    final visibleDates = state.visibleDates;

    double? previewLineTop;
    if (_dragPreviewTime != null) {
      final previewTop =
          (_dragPreviewTime!.hour * _hourHeight) +
          (_dragPreviewTime!.minute / 60) * _hourHeight;
      previewLineTop = (previewTop - 1).clamp(0.0, widget.timeAreaHeight - 2);
    }

    return DragTarget<Task>(
      onMove: (details) {
        _updateDragPreview(details.offset, visibleDates);
      },
      onLeave: (_) => _clearDragPreview(),
      onAcceptWithDetails: (details) async {
        if (_dragPreviewTime != null) {
          final taskCommands = Provider.of<TaskScheduleService>(
            context,
            listen: false,
          );
          final task = details.data;
          final old = await taskCommands.scheduleOf(task.id);
          final nextTime = _scheduleDomain.moveToWallTime(
            task.time,
            _dragPreviewTime!,
          );
          final mutation = await taskCommands.reschedule(
            task.id,
            old.copyWith(
              time: nextTime,
              notificationEnabled: task.isAllDay
                  ? false
                  : old.notificationEnabled,
              reminderOffsets: task.isAllDay ? const [] : old.reminderOffsets,
              allDayReminders: const [],
            ),
            expectedRevision: task.revision,
          );
          for (final warning in mutation.warnings) {
            getIt<AppMessageService>().showWarning(warning.message);
          }
        }
        _clearDragPreview();
      },
      onWillAcceptWithDetails: (details) => true,
      builder: (context, candidateData, rejectedData) => LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth;
          final dateColumnWidth = _getDateColumnWidth(
            availableWidth,
            visibleDates.length,
          );
          return Container(
            key: _containerKey,
            height: widget.timeAreaHeight,
            decoration: BoxDecoration(
              color: candidateData.isNotEmpty
                  ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
                  : null,
            ),
            child: Stack(
              children: [
                Column(
                  children: List.generate(
                    24,
                    (_) => _buildHourGridRow(dateColumnWidth, visibleDates),
                  ),
                ),
                Positioned.fill(
                  child: Row(
                    children: visibleDates.map((date) {
                      final normalizedDate = DateTime(
                        date.year,
                        date.month,
                        date.day,
                      );
                      return SizedBox(
                        width: dateColumnWidth,
                        height: widget.timeAreaHeight,
                        child: _buildEntryColumn(
                          normalizedDate,
                          dateColumnWidth,
                          state.days,
                        ),
                      );
                    }).toList(),
                  ),
                ),
                if (candidateData.isNotEmpty && previewLineTop != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: previewLineTop,
                    child: IgnorePointer(
                      child: Container(
                        height: 2,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHourGridRow(
    double dateColumnWidth,
    List<DateTime> visibleDates,
  ) {
    return SizedBox(
      height: _hourHeight,
      child: Row(
        children: visibleDates
            .map(
              (_) => SizedBox(width: dateColumnWidth, child: _buildGridCell()),
            )
            .toList(),
      ),
    );
  }

  Widget _buildGridCell() {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(
            color: Theme.of(
              context,
            ).colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
          bottom: BorderSide(
            color: Theme.of(
              context,
            ).colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }

  int _snapMinutes(int minutes) {
    final snapped =
        (minutes / _snapGranularityMinutes).round() * _snapGranularityMinutes;
    return snapped.clamp(0, 24 * 60 - _snapGranularityMinutes);
  }

  Widget _buildEntryColumn(
    DateTime date,
    double columnWidth,
    Map<DateTime, CalendarDayData> days,
  ) {
    final day = days[date] ?? CalendarDayData();
    final entries = <({int minutes, Widget Function(double width) builder})>[];

    for (final task in day.timedTasks) {
      final anchor = _scheduleDomain.wallAnchor(TaskSchedule.fromTask(task));
      if (anchor == null) continue;
      entries.add((
        minutes: anchor.hour * 60 + anchor.minute,
        builder: (width) =>
            CalendarTimedTaskEntry(task: task, columnWidth: width),
      ));
    }

    for (final habit in day.timedHabits) {
      final remindTime = habit.remindTime;
      if (remindTime == null) continue;
      entries.add((
        minutes: remindTime.hour * 60 + remindTime.minute,
        builder: (width) =>
            CalendarTimedHabitEntry(habit: habit, columnWidth: width),
      ));
    }

    entries.sort((a, b) => a.minutes.compareTo(b.minutes));

    const totalMinutes = 24 * 60;
    final entryWidth = columnWidth - 4;
    final slotCounts = <int, int>{};
    final children = <Widget>[];

    for (final entry in entries) {
      final snapped = _snapMinutes(entry.minutes);
      final stackIndex = slotCounts[snapped] ?? 0;
      slotCounts[snapped] = stackIndex + 1;

      final baseTop = snapped / totalMinutes * widget.timeAreaHeight;
      final top = (baseTop + stackIndex * (kCalendarEntryHeight + 2.0)).clamp(
        0.0,
        widget.timeAreaHeight - kCalendarEntryHeight,
      );

      children.add(
        Positioned(
          top: top,
          left: 2,
          right: 2,
          child: entry.builder(entryWidth),
        ),
      );
    }

    return Stack(children: children);
  }
}
