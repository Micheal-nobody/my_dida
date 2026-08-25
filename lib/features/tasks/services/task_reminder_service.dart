import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/utils/markdown_utils.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_notification_configuration.dart';
import 'package:my_dida/features/tasks/models/task_reminder_plan.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';

class TaskReminderService {
  TaskReminderService({
    TaskReminderSchedulerPort? scheduler,
    NotificationRepository? notificationRepository,
    TaskTimeDomain? timeDomain,
  }) : _scheduler = scheduler ?? getIt<TaskReminderSchedulerPort>(),
       _notificationRepository =
           notificationRepository ??
           (getIt.isRegistered<NotificationRepository>()
               ? getIt<NotificationRepository>()
               : null),
       _timeDomain = timeDomain ?? TaskTimeDomain();

  final TaskReminderSchedulerPort _scheduler;
  final NotificationRepository? _notificationRepository;
  final TaskTimeDomain _timeDomain;

  Future<void> syncReminder(Task task, {DateTime? now}) async {
    await _scheduler.cancelByTaskId(task.id);
    await _schedulePlans(task, now: now);
  }

  Future<void> _schedulePlans(Task task, {DateTime? now}) async {
    if (task.isDone ||
        task.deletedAt != null ||
        task.time.scheduleKind == TaskScheduleKind.unscheduled) {
      return;
    }
    for (final plan in await plansForTask(task, now: now)) {
      await _scheduler.schedule(plan);
    }
  }

  Future<void> cancelReminder(int taskId) async {
    await _scheduler.cancelByTaskId(taskId);
  }

  Future<void> cancelNotification(int notificationId) =>
      _scheduler.cancelByNotificationId(notificationId);

  Future<void> reconcile(Iterable<Task> activeTasks) async {
    await _scheduler.cancelAllTaskReminders();
    for (final task in activeTasks) {
      await _schedulePlans(task);
    }
  }

  Future<List<TaskReminderPlan>> plansForTask(
    Task task, {
    DateTime? now,
    List<TaskNotificationConfiguration>? configurations,
  }) async {
    final plans = <TaskReminderPlan>[];
    final comparisonTime = (now ?? DateTime.now()).toUtc();
    final resolvedConfigurations =
        configurations ??
        (_notificationRepository == null
            ? task.initialNotifications
            : await _notificationRepository.configurationsForTask(task.id));
    for (var index = 0; index < resolvedConfigurations.length; index++) {
      final configuration = resolvedConfigurations[index];
      final notificationId = configuration.notificationId ?? index + 1;
      DateTime? triggerAt;
      switch (configuration.kind) {
        case NotificationKind.timedTask:
          final base = _timeDomain.reminderBaseUtc(task.time);
          if (base != null) {
            triggerAt = base.subtract(
              Duration(minutes: configuration.offsetMinutes!),
            );
          }
        case NotificationKind.allDayTask:
          final base = task.time.startTime;
          if (base != null) {
            final localTrigger = DateTime.utc(
              base.year,
              base.month,
              base.day,
              configuration.hour!,
              configuration.minute!,
            ).subtract(Duration(days: configuration.daysBefore!));
            triggerAt = _timeDomain.localToUtc(
              localTrigger,
              task.time.timezone,
              preferredUtcOffsetMinutes:
                  configuration.preferredUtcOffsetMinutes,
              chooseFirstWhenAmbiguous: true,
              shiftForwardThroughGap: true,
            );
          }
        case NotificationKind.snoozedTask:
          triggerAt = configuration.triggerAt!.toUtc();
        case NotificationKind.pomodoro:
          continue;
      }
      if (triggerAt == null || !triggerAt.isAfter(comparisonTime)) continue;
      final plainBody = MarkdownUtils.stripMarkdown(task.description).trim();
      plans.add(
        TaskReminderPlan(
          taskId: task.id,
          triggerAt: triggerAt,
          title: task.name,
          body: plainBody.isEmpty ? null : plainBody,
          notificationId: notificationId,
        ),
      );
    }
    return plans;
  }
}
