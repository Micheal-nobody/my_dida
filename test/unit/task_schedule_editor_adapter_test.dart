import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/widgets/selectors/date_time_selector.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/task_schedule_editor.dart';
import 'package:my_dida/shared/widgets/datetime/custom_date_time_picker.dart';

void main() {
  test('编辑全天任务时保留已有全天提醒', () {
    final initialTime = TaskTime(
      startTime: DateTime.utc(2026, 8, 1),
      timezone: 'Asia/Shanghai',
      isAllDay: true,
    );
    final result = TaskScheduleEditor.fromPickerValue(
      value: CustomDateTimePickerValue(
        selectedDate: DateTime(2026, 8, 2),
        startDate: DateTime(2026, 8, 2),
        endDate: DateTime(2026, 8, 2),
        isAllDay: true,
      ),
      initialTime: initialTime,
      initialAllDayReminders: [
        AllDayReminder(daysBefore: 1, hour: 9, minute: 0),
      ],
      timezone: 'Asia/Shanghai',
      useFloatingTime: false,
    );

    expect(result.notificationEnabled, isTrue);
    expect(result.allDayReminders, hasLength(1));
    expect(result.allDayReminders.single.daysBefore, 1);
  });

  test('已有排期保留任务时区，无排期使用当前默认时区', () {
    final scheduled = TaskTime(
      startTime: DateTime.utc(2026, 7, 30, 1),
      timezone: 'Asia/Shanghai',
    );
    final unscheduled = TaskTime(timezone: 'UTC');

    expect(
      TaskScheduleEditor.timezoneForEdit(scheduled, 'America/New_York'),
      'Asia/Shanghai',
    );
    expect(
      TaskScheduleEditor.timezoneForEdit(unscheduled, 'America/New_York'),
      'America/New_York',
    );
  });

  test('固定时间点任务转换为选择器当地时间', () {
    final value = TaskScheduleEditor.toPickerValue(
      time: TaskTime(
        startTime: DateTime.utc(2026, 7, 30, 1, 30),
        timezone: 'Asia/Shanghai',
      ),
      repeat: const RepeatPattern.none(),
      notificationEnabled: true,
      reminderOffsets: const [15],
    );

    expect(value.isRange, isFalse);
    expect(value.selectedDate, DateTime(2026, 7, 30));
    expect(value.startTime, const TimeOfDay(hour: 9, minute: 30));
    expect(value.reminderOffsets, [15]);
  });

  test('固定时间点任务选择后按任务时区显示当地时间', () {
    final result = TaskScheduleEditor.fromPickerValue(
      value: CustomDateTimePickerValue(
        selectedDate: DateTime(2026, 8, 19),
        startTime: const TimeOfDay(hour: 23, minute: 41),
      ),
      initialTime: TaskTime(timezone: 'Asia/Shanghai'),
      timezone: 'Asia/Shanghai',
      useFloatingTime: false,
    );

    expect(DateTimeSelector.formatInitialTime(result.time), contains('23:41'));
  });

  test('时间段结果按全局浮动规则生成任务时间', () {
    final value = CustomDateTimePickerValue(
      selectedDate: DateTime(2026, 7, 30),
      startDate: DateTime(2026, 7, 30),
      endDate: DateTime(2026, 7, 30),
      startTime: const TimeOfDay(hour: 9, minute: 0),
      endTime: const TimeOfDay(hour: 10, minute: 0),
      isRange: true,
    );

    final result = TaskScheduleEditor.fromPickerValue(
      value: value,
      initialTime: TaskTime(timezone: 'Asia/Shanghai'),
      timezone: 'Asia/Shanghai',
      useFloatingTime: true,
    );

    expect(result.time.scheduleKind, TaskScheduleKind.range);
    expect(result.time.isFloating, isTrue);
    expect(result.time.startTime, DateTime.utc(2026, 7, 30, 9));
    expect(result.time.endTime, DateTime.utc(2026, 7, 30, 10));
  });

  test('全天任务关闭提醒且不创建全天提醒', () {
    final result = TaskScheduleEditor.fromPickerValue(
      value: CustomDateTimePickerValue(
        selectedDate: DateTime(2026, 7, 30),
        startDate: DateTime(2026, 7, 30),
        endDate: DateTime(2026, 7, 30),
        isAllDay: true,
        notificationEnabled: true,
        reminderOffsets: const [60],
      ),
      initialTime: TaskTime(timezone: 'UTC'),
      timezone: 'Asia/Shanghai',
      useFloatingTime: false,
    );

    expect(result.time.mode, TaskTimeMode.allDay);
    expect(result.notificationEnabled, isFalse);
    expect(result.reminderOffsets, isEmpty);
    expect(result.allDayReminders, isEmpty);
  });

  test('清除选择会清空排期、重复和提醒', () {
    final result = TaskScheduleEditor.fromPickerValue(
      value: CustomDateTimePickerValue.cleared(),
      initialTime: TaskTime(timezone: 'UTC'),
      timezone: 'Asia/Shanghai',
      useFloatingTime: false,
    );

    expect(result.time.scheduleKind, TaskScheduleKind.unscheduled);
    expect(result.repeat.isNone, isTrue);
    expect(result.notificationEnabled, isFalse);
  });
}
