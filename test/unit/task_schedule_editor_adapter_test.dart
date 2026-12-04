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
      startTime: DateTime(2026, 8, 1),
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
    );

    expect(result.notificationEnabled, isTrue);
    expect(result.allDayReminders, hasLength(1));
    expect(result.allDayReminders.single.daysBefore, 1);
  });

  test('时间点任务转换为选择器本地日期与时分', () {
    final value = TaskScheduleEditor.toPickerValue(
      time: TaskTime(startTime: DateTime(2026, 7, 30, 9, 30)),
      repeat: const RepeatPattern.none(),
      notificationEnabled: true,
      reminderOffsets: const [15],
    );

    expect(value.isRange, isFalse);
    expect(value.isAllDay, isFalse);
    expect(value.selectedDate, DateTime(2026, 7, 30));
    expect(value.startTime, const TimeOfDay(hour: 9, minute: 30));
    expect(value.reminderOffsets, [15]);
  });

  test('全天任务转换为选择器时不含具体时分', () {
    final value = TaskScheduleEditor.toPickerValue(
      time: TaskTime(startTime: DateTime(2026, 8, 1), isAllDay: true),
      repeat: const RepeatPattern.none(),
      notificationEnabled: false,
      reminderOffsets: const [30],
    );

    expect(value.isAllDay, isTrue);
    expect(value.selectedDate, DateTime(2026, 8, 1));
    expect(value.startTime, isNull);
    expect(value.endTime, isNull);
    expect(value.reminderOffsets, isEmpty);
  });

  test('选择时间点后直接写入本地墙上时间', () {
    final result = TaskScheduleEditor.fromPickerValue(
      value: CustomDateTimePickerValue(
        selectedDate: DateTime(2026, 8, 19),
        startTime: const TimeOfDay(hour: 23, minute: 41),
      ),
      initialTime: TaskTime(),
    );

    expect(result.time.scheduleKind, TaskScheduleKind.point);
    expect(result.time.isAllDay, isFalse);
    expect(result.time.startTime, DateTime.utc(2026, 8, 19, 23, 41));
    expect(DateTimeSelector.formatInitialTime(result.time), contains('23:41'));
  });

  test('选择时间段后直接写入本地墙上时间', () {
    final value = CustomDateTimePickerValue(
      selectedDate: DateTime(2026, 7, 30),
      startDate: DateTime(2026, 7, 30),
      endDate: DateTime(2026, 7, 30),
      startTime: const TimeOfDay(hour: 9, minute: 0),
      endTime: const TimeOfDay(hour: 10, minute: 30),
      isRange: true,
      notificationEnabled: true,
      reminderOffsets: const [15],
    );

    final result = TaskScheduleEditor.fromPickerValue(
      value: value,
      initialTime: TaskTime(),
    );

    expect(result.time.scheduleKind, TaskScheduleKind.range);
    expect(result.time.isAllDay, isFalse);
    expect(result.time.startTime, DateTime.utc(2026, 7, 30, 9));
    expect(result.time.endTime, DateTime.utc(2026, 7, 30, 10, 30));
    expect(result.notificationEnabled, isTrue);
    expect(result.reminderOffsets, [15]);
  });

  test('全天任务关闭提醒且不创建定时提醒', () {
    final result = TaskScheduleEditor.fromPickerValue(
      value: CustomDateTimePickerValue(
        selectedDate: DateTime(2026, 7, 30),
        startDate: DateTime(2026, 7, 30),
        endDate: DateTime(2026, 7, 30),
        isAllDay: true,
        notificationEnabled: true,
        reminderOffsets: const [60],
      ),
      initialTime: TaskTime(),
    );

    expect(result.time.isAllDay, isTrue);
    expect(result.time.startTime, DateTime.utc(2026, 7, 30));
    expect(result.notificationEnabled, isFalse);
    expect(result.reminderOffsets, isEmpty);
    expect(result.allDayReminders, isEmpty);
  });

  test('清除选择会清空排期、重复和提醒', () {
    final result = TaskScheduleEditor.fromPickerValue(
      value: CustomDateTimePickerValue.cleared(),
      initialTime: TaskTime(startTime: DateTime(2026, 7, 30, 9)),
    );

    expect(result.time.scheduleKind, TaskScheduleKind.unscheduled);
    expect(result.repeat.isNone, isTrue);
    expect(result.notificationEnabled, isFalse);
  });
}
