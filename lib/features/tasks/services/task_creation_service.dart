import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_reminder_delivery_coordinator.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_manager.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';
import 'package:my_dida/features/tasks/validators/task_validator.dart';

class TaskCreationIntent {
  TaskCreationIntent.withDefaults(Task draft)
    : applyDefaultTimezone = true,
      draft = draft.copyWith(copyId: false);

  TaskCreationIntent.preservingSchedule(Task draft)
    : applyDefaultTimezone = false,
      draft = draft.copyWith(copyId: false);

  final Task draft;
  final bool applyDefaultTimezone;
}

class TaskCreationService {
  TaskCreationService({
    required this.taskRepository,
    required this.reminderService,
    required this.scheduleManager,
    this.reminderCoordinator,
    required this.defaultTaskTimezone,
    required this.useFloatingTaskTime,
    TaskTimeDomain? timeDomain,
  }) : timeDomain = timeDomain ?? TaskTimeDomain();

  final TaskRepository taskRepository;
  final TaskReminderService reminderService;
  final TaskScheduleManager scheduleManager;
  final TaskReminderDeliveryCoordinator? reminderCoordinator;
  final Future<String> Function() defaultTaskTimezone;
  final Future<bool> Function() useFloatingTaskTime;
  final TaskTimeDomain timeDomain;

  Future<TaskMutationResult> create(
    TaskCreationIntent intent, {
    TaskSchedule? schedule,
  }) async {
    final task = intent.draft.copyWith(copyId: false);
    TaskValidator.validateTaskName(task.name);
    TaskValidator.validateTaskDescription(task.description);
    TaskValidator.validateChecklistId(task.checklistId);
    TaskValidator.validateRRule(task.rrule);

    final requested = schedule ?? TaskSchedule.fromTask(task);
    final initialTime = intent.applyDefaultTimezone
        ? _applyDefaultTimezone(
            requested.time,
            await defaultTaskTimezone(),
            await useFloatingTaskTime(),
          )
        : requested.time.copyWith();
    final normalized = scheduleManager.normalize(
      requested.copyWith(time: initialTime),
    );
    task
      ..time = normalized.time.copyWith()
      ..rrule = normalized.repeat
      ..initialNotifications = await getIt<NotificationRepository>()
          .insertTaskWithConfigurations(task, normalized.notifications);
    final warnings = <TaskMutationWarning>[];
    try {
      final coordinator = reminderCoordinator;
      if (coordinator == null) {
        await reminderService.syncReminder(task);
      } else {
        await coordinator.syncTask(task);
      }
    } catch (error) {
      warnings.add(
        TaskMutationWarning(
          type: TaskMutationWarningType.reminderSync,
          message: '任务已创建，但提醒注册失败：$error',
        ),
      );
    }
    return TaskMutationResult(
      primaryTaskId: task.id,
      revisions: {task.id: task.revision},
      warnings: warnings,
    );
  }

  Future<TaskMutationResult> duplicateTree(int rootTaskId) async {
    final revisions = <int, int>{};
    Future<int> duplicate(int sourceId, int? parentId) async {
      final source = await taskRepository.selectById(sourceId);
      if (source == null) throw StateError('任务不存在：$sourceId');
      final draft = source.copyWith(
        name: '${source.name} (副本)',
        parentTaskId: parentId,
        copyId: false,
      );
      final result = await create(
        TaskCreationIntent.preservingSchedule(draft),
        schedule: await scheduleManager.scheduleOf(source),
      );
      final createdId = result.primaryTaskId!;
      revisions.addAll(result.revisions);
      final children = await taskRepository.selectByParentId(sourceId);
      for (final child in children) {
        await duplicate(child.id, createdId);
      }
      return createdId;
    }

    final root = await taskRepository.selectById(rootTaskId);
    if (root == null) throw StateError('任务不存在：$rootTaskId');
    final createdRootId = await duplicate(rootTaskId, root.parentTaskId);
    return TaskMutationResult(
      primaryTaskId: createdRootId,
      revisions: revisions,
    );
  }

  TaskTime _applyDefaultTimezone(
    TaskTime source,
    String timezone,
    bool floating,
  ) {
    if (source.isAllDay || floating) {
      return source.copyWith(timezone: timezone, isFloating: floating);
    }
    DateTime? resolve(DateTime? value) {
      if (value == null) return null;
      final wall = DateTime.utc(
        value.year,
        value.month,
        value.day,
        value.hour,
        value.minute,
        value.second,
        value.millisecond,
        value.microsecond,
      );
      return timeDomain.localToUtc(wall, timezone);
    }

    return TaskTime(
      startTime: resolve(source.startTime),
      endTime: resolve(source.endTime),
      timezone: timezone,
    );
  }
}
