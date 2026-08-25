import 'package:flutter/material.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';
import 'package:my_dida/shared/widgets/datetime/custom_date_time_picker.dart';
import 'package:provider/provider.dart';

class TaskScheduleEditResult {
  const TaskScheduleEditResult({
    required this.time,
    required this.repeat,
    required this.notificationEnabled,
    this.reminderOffsets = const [],
    this.allDayReminders = const [],
  });

  final TaskTime time;
  final RepeatPattern repeat;
  final bool notificationEnabled;
  final List<int> reminderOffsets;
  final List<AllDayReminder> allDayReminders;
}

/// 在任务排期模型与通用日期时间选择器之间转换数据。
class TaskScheduleEditor {
  static Future<TaskScheduleEditResult?> show(
    BuildContext context, {
    TaskSchedule? initialSchedule,
    TaskTime? initialTime,
  }) async {
    final settings = context.read<SidebarConfigProvider>();
    final timezone = await settings.resolveDefaultTaskTimezone();
    if (!context.mounted) return null;

    final source =
        initialTime ?? initialSchedule?.time ?? TaskTime(timezone: timezone);
    final scheduleTimezone = timezoneForEdit(source, timezone);
    final initialValue = toPickerValue(
      time: source,
      repeat: initialSchedule?.repeat ?? const RepeatPattern.none(),
      notificationEnabled: initialSchedule?.notificationEnabled ?? false,
      reminderOffsets: initialSchedule?.reminderOffsets ?? const [],
    );
    final picked = await CustomDateTimePickerModal.show(
      context: context,
      initialValue: initialValue,
    );
    if (picked == null) return null;

    return fromPickerValue(
      value: picked,
      initialTime: source,
      initialAllDayReminders:
          initialSchedule?.allDayReminders ?? const <AllDayReminder>[],
      timezone: scheduleTimezone,
      useFloatingTime: settings.config.useFloatingTaskTime,
    );
  }

  @visibleForTesting
  static String timezoneForEdit(TaskTime source, String defaultTimezone) =>
      source.scheduleKind == TaskScheduleKind.unscheduled
      ? defaultTimezone
      : source.timezone;

  @visibleForTesting
  static CustomDateTimePickerValue toPickerValue({
    required TaskTime time,
    required RepeatPattern repeat,
    required bool notificationEnabled,
    required List<int> reminderOffsets,
  }) {
    final domain = TaskTimeDomain();
    DateTime? wall(DateTime? value) {
      if (value == null) return null;
      return time.mode == TaskTimeMode.fixed
          ? domain.utcToWall(value, time.timezone)
          : value;
    }

    final start = wall(time.startTime);
    final end = wall(time.endTime);
    final isRange = time.scheduleKind == TaskScheduleKind.range;
    final isAllDay = time.mode == TaskTimeMode.allDay;
    final selected = start;

    return CustomDateTimePickerValue(
      selectedDate: _dateOnly(selected),
      startDate: _dateOnly(start),
      endDate: _dateOnly(isRange ? end : selected),
      startTime: isAllDay ? null : _timeOfDay(start),
      endTime: isAllDay || !isRange ? null : _timeOfDay(end),
      isAllDay: isAllDay,
      rrule: repeat,
      reminderOffsets: isAllDay ? const [] : List<int>.from(reminderOffsets),
      notificationEnabled: !isAllDay && notificationEnabled,
      isRange: isRange,
    );
  }

  @visibleForTesting
  static TaskScheduleEditResult fromPickerValue({
    required CustomDateTimePickerValue value,
    required TaskTime initialTime,
    List<AllDayReminder> initialAllDayReminders = const [],
    required String timezone,
    required bool useFloatingTime,
  }) {
    final cleared =
        value.selectedDate == null &&
        value.startDate == null &&
        value.endDate == null;
    if (cleared) {
      return TaskScheduleEditResult(
        time: TaskTime(timezone: timezone),
        repeat: const RepeatPattern.none(),
        notificationEnabled: false,
      );
    }

    final isRange = value.isRange;
    final isAllDay = value.isAllDay || (!isRange && value.startTime == null);
    final startDate = value.startDate ?? value.selectedDate;
    final endDate = value.endDate ?? value.selectedDate ?? startDate;
    final startWall = _wall(
      isRange ? startDate : value.selectedDate ?? startDate,
      isAllDay ? null : value.startTime,
    );
    final endWall = isRange
        ? _wall(endDate, isAllDay ? null : value.endTime)
        : null;

    if (startWall == null || (isRange && endWall == null)) {
      throw const TaskTimeDomainException('请选择完整的任务日期与时间');
    }

    final time = isAllDay
        ? TaskTime(
            startTime: startWall,
            endTime: isRange ? endWall : null,
            timezone: timezone,
            isAllDay: true,
          )
        : TaskTime(
            startTime: _resolveWall(
              startWall,
              timezone,
              useFloatingTime,
              initialTime.startTime,
              initialTime,
            ),
            endTime: isRange
                ? _resolveWall(
                    endWall!,
                    timezone,
                    useFloatingTime,
                    initialTime.endTime,
                    initialTime,
                  )
                : null,
            timezone: timezone,
            isFloating: useFloatingTime,
          );

    final reminders = isAllDay
        ? const <int>[]
        : List<int>.from(value.reminderOffsets);
    final allDayReminders = isAllDay && initialTime.isAllDay
        ? List<AllDayReminder>.from(initialAllDayReminders)
        : const <AllDayReminder>[];
    final notificationEnabled = isAllDay
        ? allDayReminders.isNotEmpty
        : value.notificationEnabled && reminders.isNotEmpty;
    return TaskScheduleEditResult(
      time: time,
      repeat: value.rrule,
      notificationEnabled: notificationEnabled,
      reminderOffsets: notificationEnabled ? reminders : const [],
      allDayReminders: allDayReminders,
    );
  }

  static DateTime _resolveWall(
    DateTime wall,
    String timezone,
    bool floating,
    DateTime? initialInstant,
    TaskTime initialTime,
  ) {
    if (floating) return wall;
    final domain = TaskTimeDomain();
    if (initialInstant != null && initialTime.mode == TaskTimeMode.fixed) {
      final initialWall = domain.utcToWall(
        initialInstant,
        initialTime.timezone,
      );
      if (_sameWall(initialWall, wall) && initialTime.timezone == timezone) {
        return initialInstant.toUtc();
      }
    }
    return domain.resolveAutomaticOccurrence(wall, timezone);
  }

  static DateTime? _wall(DateTime? date, TimeOfDay? time) {
    if (date == null) return null;
    return DateTime.utc(
      date.year,
      date.month,
      date.day,
      time?.hour ?? 0,
      time?.minute ?? 0,
    );
  }

  static DateTime? _dateOnly(DateTime? value) =>
      value == null ? null : DateTime(value.year, value.month, value.day);

  static TimeOfDay? _timeOfDay(DateTime? value) =>
      value == null ? null : TimeOfDay.fromDateTime(value);

  static bool _sameWall(DateTime left, DateTime right) =>
      left.year == right.year &&
      left.month == right.month &&
      left.day == right.day &&
      left.hour == right.hour &&
      left.minute == right.minute;
}
