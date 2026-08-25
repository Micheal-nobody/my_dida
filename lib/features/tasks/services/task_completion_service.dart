import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_notification_configuration.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/services/task_mutation_support.dart';
import 'package:my_dida/features/tasks/services/task_reminder_delivery_coordinator.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';

class TaskCompletionService extends TaskMutationSupport {
  TaskCompletionService(
    super.taskRepository, {
    required this.reminderService,
    this.reminderCoordinator,
    TaskTimeDomain? timeDomain,
  }) : timeDomain = timeDomain ?? TaskTimeDomain();

  final TaskReminderService reminderService;
  final TaskReminderDeliveryCoordinator? reminderCoordinator;
  final TaskTimeDomain timeDomain;

  Future<TaskMutationResult> setCompleted(
    int taskId,
    bool completed, {
    int? expectedRevision,
  }) async {
    final task = await load(taskId, expectedRevision: expectedRevision);
    if (task.isDone == completed) {
      return TaskMutationResult(
        primaryTaskId: task.id,
        revisions: {task.id: task.revision},
      );
    }
    task
      ..isDone = completed
      ..revision = task.revision + 1;
    await taskRepository.update(task);

    final affected = <Task>[task];
    final warnings = <TaskMutationWarning>[];
    try {
      await _sync(task);
    } catch (error) {
      warnings.add(
        TaskMutationWarning(
          type: TaskMutationWarningType.reminderSync,
          message: '完成状态已保存，但提醒同步失败：$error',
        ),
      );
    }
    if (completed && !task.rrule.isNone) {
      final next = await _createNextOccurrence(task);
      if (next != null) affected.add(next);
    }
    return TaskMutationResult(
      primaryTaskId: task.id,
      revisions: {for (final item in affected) item.id: item.revision},
      warnings: warnings,
      undo: TaskMutationUndo(
        kind: 'completion',
        taskIds: affected.map((item) => item.id).toList(),
      ),
    );
  }

  Future<TaskMutationResult> undoCompletion(
    TaskMutationResult completion,
  ) async {
    final undo = completion.undo;
    final originalId = completion.primaryTaskId;
    if (undo == null || undo.kind != 'completion' || originalId == null) {
      throw StateError('该结果不包含可撤销的完成操作');
    }
    for (final taskId in undo.taskIds) {
      final task = await load(taskId);
      final expected = completion.revisions[taskId];
      if (expected == null || task.revision != expected) {
        throw TaskRevisionConflict(
          taskId: taskId,
          expected: expected ?? -1,
          actual: task.revision,
        );
      }
    }
    for (final generatedId in undo.taskIds.where((id) => id != originalId)) {
      await taskRepository.deleteTreePermanently(generatedId);
      try {
        final coordinator = reminderCoordinator;
        if (coordinator == null) {
          await reminderService.cancelReminder(generatedId);
        } else {
          await coordinator.cancelTask(generatedId);
        }
      } catch (_) {
        // 数据撤销优先，提醒会由前台恢复时的校准流程清理。
      }
    }
    return setCompleted(
      originalId,
      false,
      expectedRevision: completion.revisions[originalId],
    );
  }

  Future<Task?> _createNextOccurrence(Task task) async {
    final anchor = task.scheduleAnchor;
    if (anchor == null) return null;
    final wallAnchor = task.time.mode == TaskTimeMode.fixed
        ? timeDomain.utcToWall(anchor, task.time.timezone)
        : anchor;
    final nextValue = task.rrule.nextOccurrenceAfter(wallAnchor, wallAnchor);

    if (nextValue == null) return null;
    final nextAnchor = task.time.mode == TaskTimeMode.fixed
        ? timeDomain.resolveAutomaticOccurrence(nextValue, task.time.timezone)
        : nextValue;
    final duration = task.startTime != null && task.endTime != null
        ? task.endTime!.difference(task.startTime!)
        : Duration.zero;
    final nextTime = task.time.scheduleKind == TaskScheduleKind.point
        ? TaskTime(
            startTime: nextAnchor,
            timezone: task.time.timezone,
            isAllDay: task.isAllDay,
            isFloating: task.time.isFloating,
          )
        : TaskTime(
            startTime: nextAnchor,
            endTime: nextAnchor.add(duration),
            timezone: task.time.timezone,
            isAllDay: task.isAllDay,
            isFloating: task.time.isFloating,
          );
    final next = Task(
      name: task.name,
      description: task.description,
      checkpoints: task.checkpoints
          .map((item) => CheckPoint(name: item.name))
          .toList(),
      initialTime: nextTime,
      parentTaskId: task.parentTaskId,
      checklistId: task.checklistId,
      columnId: task.columnId,
      sortOrder: task.sortOrder,
      rrule: task.rrule,
    );
    await taskRepository.addTask(next);
    next.initialNotifications = await getIt<NotificationRepository>()
        .replaceTaskConfigurations(
          next.id,
          (await getIt<NotificationRepository>().configurationsForTask(task.id))
              .where(
                (item) =>
                    item.kind == NotificationKind.timedTask ||
                    item.kind == NotificationKind.allDayTask,
              )
              .map(
                (item) => switch (item.kind) {
                  NotificationKind.timedTask =>
                    TaskNotificationConfiguration.timed(
                      offsetMinutes: item.offsetMinutes!,
                    ),
                  NotificationKind.allDayTask =>
                    TaskNotificationConfiguration.allDay(
                      daysBefore: item.daysBefore!,
                      hour: item.hour!,
                      minute: item.minute!,
                      preferredUtcOffsetMinutes: item.preferredUtcOffsetMinutes,
                    ),
                  _ => throw StateError('临时通知不能复制到下一周期'),
                },
              )
              .toList(),
        );
    try {
      await _sync(next);
    } catch (_) {
      // 下一个周期任务已经提交，提醒失败由后续协调器重试。
    }
    return next;
  }

  Future<void> _sync(Task task) {
    final coordinator = reminderCoordinator;
    return coordinator == null
        ? reminderService.syncReminder(task)
        : coordinator.syncTask(task);
  }
}
