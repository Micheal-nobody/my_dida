import 'package:flutter/material.dart';
import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';
import 'package:my_dida/shared/widgets/datetime/custom_date_time_picker.dart';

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
    final source = initialTime ?? initialSchedule?.time ?? TaskTime();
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
    );
  }

  @visibleForTesting
  static CustomDateTimePickerValue toPickerValue({
    required TaskTime time,
    required RepeatPattern repeat,
    required bool notificationEnabled,
    required List<int> reminderOffsets,
  }) {
    final start = time.startTime;
    final isAllDay = time.isAllDay;

    return CustomDateTimePickerValue(
      selectedDate: _dateOnly(start),
      startTime: isAllDay ? null : _timeOfDay(start),
      rrule: repeat,
      reminderOffsets: isAllDay ? const [] : List<int>.from(reminderOffsets),
      notificationEnabled: !isAllDay && notificationEnabled,
    );
  }

  @visibleForTesting
  static TaskScheduleEditResult fromPickerValue({
    required CustomDateTimePickerValue value,
    required TaskTime initialTime,
    List<AllDayReminder> initialAllDayReminders = const [],
  }) {
    final cleared = value.selectedDate == null;
    if (cleared) {
      return TaskScheduleEditResult(
        time: TaskTime(),
        repeat: const RepeatPattern.none(),
        notificationEnabled: false,
      );
    }

    final isAllDay = value.startTime == null;
    final startWall = _wall(value.selectedDate, value.startTime);

    if (startWall == null) {
      throw const TaskScheduleDomainException('请选择完整的任务日期与时间');
    }

    final time = isAllDay
        ? TaskTime(startTime: startWall, isAllDay: true)
        : TaskTime(startTime: startWall);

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

  static DateTime? _wall(DateTime? date, TimeOfDay? time) {
    if (date == null) return null;
    return DateTime(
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
}
