import 'package:flutter/material.dart';
import 'package:my_dida/core/utils/time_utils.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';

/// 任务时间信息封装类
///
/// 封装了任务相关的所有时间信息，简化了时间处理逻辑
class TaskTimeInfo {
  TaskTimeInfo({
    this.selectedDate,
    this.startTime,
    this.endTime,
    this.startDateTime,
    this.endDateTime,
    this.isAllDay = false,
    RepeatPattern? rrule,
    this.startDate,
    this.endDate,
    this.notificationEnabled = false,
    this.reminderOffsets = const [],
  }) : rrule = rrule ?? const RepeatPattern.none();

  /// 从 Task 对象创建 TaskTimeInfo
  factory TaskTimeInfo.fromTask(Task? task) {
    if (task == null) {
      // 为新任务不设置默认时间，让用户主动选择
      final now = DateTime.now();
      return TaskTimeInfo(selectedDate: now.dateOnly);
    }

    final taskStart = task.time.startTime;
    final taskEnd = task.time.endTime;
    final DateTime selectedDate =
        taskStart ?? taskEnd ?? DateTime.now().dateOnly;
    TimeOfDay? startTime;
    TimeOfDay? endTime;

    // 处理开始时间
    if (taskStart != null) {
      if (taskStart.justDate) {
        // 只有日期信息，不设置时间，让CalendarWidget显示"无"
        startTime = null;
      } else {
        startTime = TimeOfDay(hour: taskStart.hour, minute: taskStart.minute);
      }
    }

    // 处理结束时间
    if (taskEnd != null && !taskEnd.justDate) {
      endTime = TimeOfDay(hour: taskEnd.hour, minute: taskEnd.minute);
    }

    return TaskTimeInfo(
      selectedDate: selectedDate,
      startTime: startTime,
      endTime: endTime,
      startDateTime: taskStart,
      endDateTime: taskEnd,
      rrule: task.rrule,
      startDate: taskStart != null
          ? DateTime(taskStart.year, taskStart.month, taskStart.day)
          : null,
      endDate: taskEnd != null
          ? DateTime(taskEnd.year, taskEnd.month, taskEnd.day)
          : null,
      notificationEnabled: task.notificationEnabled,
      reminderOffsets: List<int>.from(task.reminderOffsets),
    );
  }

  DateTime? selectedDate;
  TimeOfDay? startTime;
  TimeOfDay? endTime;
  DateTime? startDateTime;
  DateTime? endDateTime;
  bool isAllDay;
  RepeatPattern rrule;
  bool notificationEnabled;
  List<int> reminderOffsets;

  // 独立的开始和结束日期（用于时间段模式）
  DateTime? startDate;
  DateTime? endDate;

  /// 是否只有日期（没有具体时间）
  bool get isTimeOnlyDate =>
      startDateTime != null &&
      startDateTime!.hour == 0 &&
      startDateTime!.minute == 0;

  /// 获取最终的开始时间
  DateTime? getFinalStartTime() {
    if (startDateTime == null && startDate == null && startTime == null) {
      return null;
    }
    // 优先使用完整的DateTime信息
    if (startDateTime != null) {
      return startDateTime;
    }

    // 使用独立的开始日期和时间
    if (startDate != null && startTime != null) {
      return DateTime(
        startDate!.year,
        startDate!.month,
        startDate!.day,
        startTime!.hour,
        startTime!.minute,
      );
    }

    // 回退到使用统一的日期和时间信息
    if (selectedDate != null && startTime != null) {
      return DateTime(
        selectedDate!.year,
        selectedDate!.month,
        selectedDate!.day,
        startTime!.hour,
        startTime!.minute,
      );
    }

    // 如果只有独立开始日期，返回日期（时间为00:00）
    if (startDate != null) {
      return startDate;
    }

    // 如果只有日期，返回日期（时间为00:00）
    return selectedDate;
  }

  @override
  String toString() =>
      'TaskTimeInfo{selectedDate: $selectedDate, startTime: $startTime, endTime: $endTime, startDateTime: $startDateTime, endDateTime: $endDateTime, isAllDay: $isAllDay, rrule: $rrule, startDate: $startDate, endDate: $endDate}';
}
