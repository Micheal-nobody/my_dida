import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/services/task_reminder_delivery_coordinator.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';
import 'package:my_dida/features/tasks/validators/task_validator.dart';

/// 任务排期的外部 seam：完整校验、保存并同步提醒。
class TaskScheduleManager {
  TaskScheduleManager({
    NotificationRepository? notificationRepository,
    TaskReminderService? taskReminderService,
    TaskReminderDeliveryCoordinator? reminderCoordinator,
    TaskTimeDomain? timeDomain,
  }) : _notificationRepository =
           notificationRepository ?? getIt<NotificationRepository>(),
       _taskReminderService =
           taskReminderService ?? getIt<TaskReminderService>(),
       _reminderCoordinator = reminderCoordinator,
       _timeDomain = timeDomain ?? TaskTimeDomain();

  final NotificationRepository _notificationRepository;
  final TaskReminderService _taskReminderService;
  final TaskReminderDeliveryCoordinator? _reminderCoordinator;
  final TaskTimeDomain _timeDomain;

  Future<TaskSchedule> scheduleOf(Task task) async => TaskSchedule.fromTask(
    task,
    notifications: await _notificationRepository.configurationsForTask(task.id),
  );

  TaskSchedule normalize(TaskSchedule draft) {
    final time = draft.time.copyWith()..validate();
    if (!_timeDomain.isValidTimezone(time.timezone)) {
      throw ValidationException('无效的 IANA 时区：${time.timezone}');
    }
    TaskValidator.validateRRule(draft.repeat);
    if (time.scheduleKind == TaskScheduleKind.unscheduled) {
      if (!draft.repeat.isNone || draft.notifications.isNotEmpty) {
        throw const ValidationException('无排期任务不能设置重复规则或提醒计划');
      }
      return TaskSchedule.unscheduled(timezone: time.timezone);
    }
    for (final notification in draft.notifications) {
      if (time.mode == TaskTimeMode.allDay &&
          notification.kind != NotificationKind.allDayTask &&
          notification.kind != NotificationKind.snoozedTask) {
        throw const ValidationException('全天任务只能设置全天提醒');
      }
      if (time.mode != TaskTimeMode.allDay &&
          notification.kind == NotificationKind.allDayTask) {
        throw const ValidationException('定时任务不能设置全天提醒');
      }
      notification.toNotification().validate();
      if (notification.kind == NotificationKind.timedTask) {
        TaskValidator.validateTaskReminderConfiguration(
          notificationEnabled: true,
          reminderOffsetMinutes: notification.offsetMinutes,
          startTime: time.startTime,
          isAllDay: false,
        );
      }
    }
    return TaskSchedule(
      time: time,
      repeat: draft.repeat,
      notifications: List.of(draft.notifications),
    );
  }

  Future<void> initialize(Task task, TaskSchedule draft) async {
    final normalized = normalize(draft);
    _assign(task, normalized);
    if (task.id > 0) {
      await _notificationRepository.replaceTaskConfigurations(
        task.id,
        normalized.notifications,
      );
    }
  }

  Future<TaskMutationResult> apply(Task task, TaskSchedule draft) async {
    final next = normalize(draft);
    _assign(task, next);
    task.revision++;
    task.initialNotifications = await _notificationRepository
        .saveTaskWithConfigurations(task, next.notifications);
    return syncReminder(task);
  }

  Future<TaskMutationResult> syncReminder(Task task) async {
    try {
      final coordinator = _reminderCoordinator;
      if (coordinator == null) {
        await _taskReminderService.syncReminder(task);
      } else {
        await coordinator.syncTask(task);
      }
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
      ..rrule = schedule.repeat;
  }
}
