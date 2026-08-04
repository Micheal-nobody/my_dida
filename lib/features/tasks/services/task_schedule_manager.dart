import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';
import 'package:my_dida/features/tasks/validators/task_validator.dart';

/// 任务排期的外部 seam：完整校验、保存并同步提醒。
class TaskScheduleManager {
  TaskScheduleManager({
    TaskRepository? taskRepository,
    TaskReminderService? taskReminderService,
    TaskTimeDomain? timeDomain,
  }) : _taskRepository = taskRepository ?? getIt<TaskRepository>(),
       _taskReminderService =
           taskReminderService ?? getIt<TaskReminderService>(),
       _timeDomain = timeDomain ?? TaskTimeDomain();

  final TaskRepository _taskRepository;
  final TaskReminderService _taskReminderService;
  final TaskTimeDomain _timeDomain;

  TaskSchedule scheduleOf(Task task) => TaskSchedule.fromTask(task);

  TaskSchedule normalize(TaskSchedule draft) {
    final time = draft.time.copyWith();
    time.validate();
    if (!_timeDomain.isValidTimezone(time.timezone)) {
      throw ValidationException('无效的 IANA 时区：${time.timezone}');
    }
    TaskValidator.validateRRule(draft.repeat);

    if (time.scheduleKind == TaskScheduleKind.unscheduled) {
      if (!draft.repeat.isNone ||
          draft.notificationEnabled ||
          draft.reminderOffsets.isNotEmpty ||
          draft.allDayReminders.isNotEmpty) {
        throw const ValidationException('无排期任务不能设置重复规则或提醒计划');
      }
      return TaskSchedule.unscheduled(timezone: time.timezone);
    }

    if (!draft.notificationEnabled &&
        (draft.reminderOffsets.isNotEmpty ||
            draft.allDayReminders.isNotEmpty)) {
      throw const ValidationException('关闭提醒时不能保留提醒计划');
    }

    if (draft.notificationEnabled && time.mode == TaskTimeMode.allDay) {
      if (draft.allDayReminders.isEmpty) {
        throw const ValidationException('全天任务启用提醒时必须设置提醒时间');
      }
      for (final reminder in draft.allDayReminders) {
        if (reminder.daysBefore < 0 ||
            reminder.hour < 0 ||
            reminder.hour > 23 ||
            reminder.minute < 0 ||
            reminder.minute > 59) {
          throw const ValidationException('全天提醒计划无效');
        }
      }
    }

    if (draft.notificationEnabled && time.mode != TaskTimeMode.allDay) {
      if (draft.reminderOffsets.isEmpty) {
        throw const ValidationException('定时任务启用提醒时必须设置提醒偏移');
      }
      final anchor = time.scheduleKind == TaskScheduleKind.range
          ? time.startTime
          : time.endTime;
      for (final offset in draft.reminderOffsets) {
        TaskValidator.validateTaskReminderConfiguration(
          notificationEnabled: true,
          reminderOffsetMinutes: offset,
          startTime: anchor,
          isAllDay: false,
        );
      }
    }

    return TaskSchedule(
      time: time,
      repeat: draft.repeat,
      notificationEnabled: draft.notificationEnabled,
      reminderOffsets: time.mode == TaskTimeMode.allDay
          ? const []
          : List<int>.from(draft.reminderOffsets),
      allDayReminders: time.mode == TaskTimeMode.allDay
          ? draft.allDayReminders.map((item) => item.copy()).toList()
          : const [],
    );
  }

  void initialize(Task task, TaskSchedule draft) {
    _assign(task, normalize(draft));
  }

  Future<TaskMutationResult> apply(Task task, TaskSchedule draft) async {
    final next = normalize(draft);
    final previous = scheduleOf(task);
    _assign(task, next);
    task.revision++;
    try {
      await _taskRepository.update(task);
    } catch (_) {
      _assign(task, previous);
      task.revision--;
      rethrow;
    }
    return syncReminder(task);
  }

  Future<TaskMutationResult> syncReminder(Task task) async {
    try {
      await _taskReminderService.syncReminder(task);
      return TaskMutationResult(
        primaryTaskId: task.id,
        revisions: {task.id: task.revision},
      );
    } catch (error) {
      return TaskMutationResult(
        primaryTaskId: task.id,
        revisions: {task.id: task.revision},
        warnings: [
          TaskMutationWarning(
            type: TaskMutationWarningType.reminderSync,
            message: '排期已保存，但提醒注册失败：$error',
          ),
        ],
      );
    }
  }

  void _assign(Task task, TaskSchedule schedule) {
    task
      ..time = schedule.time.copyWith()
      ..rrule = schedule.repeat
      ..notificationEnabled = schedule.notificationEnabled
      ..reminderOffsets = List<int>.from(schedule.reminderOffsets)
      ..reminderOffsetMinutes = schedule.reminderOffsets.firstOrNull
      ..allDayReminders = schedule.allDayReminders
          .map((item) => item.copy())
          .toList();
  }
}
