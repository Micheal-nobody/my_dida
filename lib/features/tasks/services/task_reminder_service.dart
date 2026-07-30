import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/core/utils/markdown_utils.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_reminder_plan.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_reminder_scheduler_port.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';
import 'package:my_dida/features/tasks/validators/task_validator.dart';

class TaskReminderService {
  TaskReminderService({
    TaskReminderSchedulerPort? scheduler,
    TaskTimeDomain? timeDomain,
  }) : _scheduler = scheduler ?? getIt<TaskReminderSchedulerPort>(),
       _timeDomain = timeDomain ?? TaskTimeDomain();

  final TaskReminderSchedulerPort _scheduler;
  final TaskTimeDomain _timeDomain;

  void validateTaskReminderConfiguration({
    required bool notificationEnabled,
    required int? reminderOffsetMinutes,
    required DateTime? startTime,
    required bool isAllDay,
  }) {
    TaskValidator.validateTaskReminderConfiguration(
      notificationEnabled: notificationEnabled,
      reminderOffsetMinutes: reminderOffsetMinutes,
      startTime: startTime,
      isAllDay: isAllDay,
    );
  }

  /// 核心命令式高杠杆 API：同步任务的本地提醒状态
  Future<void> syncReminder(Task task, {DateTime? now}) async {
    await _scheduler.cancelByTaskId(task.id);
    if (!task.notificationEnabled ||
        task.isDone ||
        task.time.scheduleKind == TaskScheduleKind.unscheduled) {
      return;
    }

    final plans = plansForTask(task, now: now);
    for (final plan in plans) {
      await _scheduler.schedule(plan);
    }
  }

  /// 核心命令式高杠杆 API：取消指定任务的本地提醒
  Future<void> cancelReminder(int taskId) async {
    await _scheduler.cancelByTaskId(taskId);
  }

  Future<void> reconcile(Iterable<Task> activeTasks) async {
    await _scheduler.cancelAll();
    for (final task in activeTasks) {
      await syncReminder(task);
    }
  }

  List<TaskReminderPlan> plansForTask(Task task, {DateTime? now}) {
    final List<TaskReminderPlan> plans = [];
    final comparisonTime = (now ?? DateTime.now()).toUtc();

    if (task.isAllDay) {
      final base = task.time.endTime;
      if (base == null) return plans;
      for (int i = 0; i < task.allDayReminders.length; i++) {
        final reminder = task.allDayReminders[i];
        final localTrigger = DateTime.utc(
          base.year,
          base.month,
          base.day,
          reminder.hour,
          reminder.minute,
        ).subtract(Duration(days: reminder.daysBefore));
        final triggerAt = _timeDomain.localToUtc(
          localTrigger,
          task.time.timezone,
          preferredUtcOffsetMinutes: reminder.preferredUtcOffsetMinutes,
          chooseFirstWhenAmbiguous: true,
          shiftForwardThroughGap: true,
        );
        if (triggerAt.isAfter(comparisonTime)) {
          plans.add(_plan(task, triggerAt, i));
        }
      }
      return plans;
    }

    final offsets = task.reminderOffsets.isNotEmpty
        ? task.reminderOffsets
        : (task.reminderOffsetMinutes != null
              ? [task.reminderOffsetMinutes!]
              : <int>[]);

    for (int i = 0; i < offsets.length; i++) {
      final offset = offsets[i];
      try {
        validateTaskReminderConfiguration(
          notificationEnabled: task.notificationEnabled,
          reminderOffsetMinutes: offset,
          startTime: task.time.scheduleKind == TaskScheduleKind.range
              ? task.time.startTime
              : task.time.endTime,
          isAllDay: task.isAllDay,
        );
      } on ValidationException {
        continue;
      }

      final base = _timeDomain.reminderBaseUtc(task.time);
      if (base == null) continue;
      final triggerAt = base.subtract(Duration(minutes: offset));
      if (!triggerAt.isAfter(comparisonTime)) {
        continue;
      }

      plans.add(_plan(task, triggerAt, i));
    }
    return plans;
  }

  TaskReminderPlan _plan(Task task, DateTime triggerAt, int index) {
    final plainBody = MarkdownUtils.stripMarkdown(task.description).trim();
    return TaskReminderPlan(
      taskId: task.id,
      triggerAt: triggerAt,
      title: task.name,
      body: plainBody.isEmpty ? null : plainBody,
      notificationId: task.id * 10 + index,
    );
  }
}
