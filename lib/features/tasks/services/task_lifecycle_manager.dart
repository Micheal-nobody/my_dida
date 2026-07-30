import 'dart:async';

import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/attachment_service.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';
import 'package:my_dida/features/tasks/validators/task_validator.dart';

class TaskLifecycleManager {
  TaskLifecycleManager({
    TaskRepository? taskRepository,
    TaskReminderService? taskReminderService,
    AttachmentService? attachmentService,
    Future<bool> Function(int checklistId)? checklistExists,
    Future<String> Function()? defaultTaskTimezone,
    TaskTimeDomain? timeDomain,
  }) : _taskRepository = taskRepository ?? getIt<TaskRepository>(),
       _taskReminderService =
           taskReminderService ?? getIt<TaskReminderService>(),
       _attachmentService = attachmentService ?? getIt<AttachmentService>(),
       _checklistExists = checklistExists ?? ((_) async => true),
       _defaultTaskTimezone = defaultTaskTimezone ?? (() async => 'UTC'),
       _timeDomain = timeDomain ?? TaskTimeDomain();

  final TaskRepository _taskRepository;
  final TaskReminderService _taskReminderService;
  final AttachmentService _attachmentService;
  final Future<bool> Function(int checklistId) _checklistExists;
  final Future<String> Function() _defaultTaskTimezone;
  final TaskTimeDomain _timeDomain;
  Future<void> updatePriority(Task task, TaskPriority newPriority) async {
    try {
      await _updateTaskHelper(
        task: task,
        mutate: (draft) => draft.priority = newPriority,
        description: '修改了任务"${task.name}"的优先级',
      );
    } catch (e) {
      throw TaskException('Failed to update task priority: ${e.toString()}');
    }
  }

  Future<void> updateTags(Task task, List<String> newTags) async {
    try {
      await _updateTaskHelper(
        task: task,
        mutate: (draft) => draft.tags = List.from(newTags),
        description: '修改了任务"${task.name}"的标签',
      );
    } catch (e) {
      throw TaskException('Failed to update task tags: ${e.toString()}');
    }
  }

  Future<Task> addTask(Task newTask) async {
    final initialTime = newTask.usesDefaultTimezone
        ? _applyDefaultTimezone(newTask.time, await _defaultTaskTimezone())
        : newTask.time.copyWith();
    final task = await _createTask(
      name: newTask.name,
      isAllDay: newTask.isAllDay,
      description: newTask.description,
      startTime: newTask.startTime,
      endTime: newTask.endTime,
      parentTaskId: newTask.parentTaskId,
      checklistId: newTask.checklistId,
      columnId: newTask.columnId,
      sortOrder: newTask.sortOrder,
      rrule: newTask.rrule,
      notificationEnabled: newTask.notificationEnabled,
      reminderOffsetMinutes: newTask.reminderOffsetMinutes,
      reminderOffsets: newTask.reminderOffsets,
      priority: newTask.priority,
      tags: newTask.tags,
      checkpoints: newTask.checkpoints,
      initialTime: initialTime,
      allDayReminders: newTask.allDayReminders,
      initialCreatedAt: newTask.createdAt,
      completedAt: newTask.completedAt,
    );
    return task;
  }

  TaskTime _applyDefaultTimezone(TaskTime source, String timezone) {
    if (source.mode != TaskTimeMode.fixed) {
      return source.copyWith(timezone: timezone);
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
      return _timeDomain.localToUtc(wall, timezone);
    }

    return TaskTime(
      startTime: resolve(source.startTime),
      endTime: resolve(source.endTime),
      timezone: timezone,
    );
  }

  Future<void> updateTaskIsDone(Task task, bool value) async {
    try {
      await _taskRepository.updateTaskIsDone(task, value);

      await _syncTaskReminder(task);

      if (value && !task.rrule.isNone) {
        await _createRecurringTask(task);
      }
    } catch (e) {
      throw TaskException('Failed to update task completion: ${e.toString()}');
    }
  }

  Future<void> updateTitle(Task task, String newTitle) async {
    try {
      TaskValidator.validateTaskName(newTitle);
      await _updateTaskHelper(
        task: task,
        mutate: (draft) => draft.name = newTitle.trim(),
        description: '${UIStrings.modifiedTaskTitle}"${newTitle.trim()}"',
        syncReminder: true,
      );
    } catch (e) {
      throw TaskException('Failed to update task title: ${e.toString()}');
    }
  }

  Future<void> updateDescription(Task task, String newDesc) async {
    try {
      TaskValidator.validateTaskDescription(newDesc);
      await _updateTaskHelper(
        task: task,
        mutate: (draft) => draft.description = newDesc.trim(),
        description:
            '${UIStrings.modifiedTaskDescription}"${task.name}"${UIStrings.descriptionSuffix}',
        syncReminder: true,
      );
    } catch (e) {
      throw TaskException('Failed to update task description: ${e.toString()}');
    }
  }

  Future<void> toggleCheckpoint(Task task, int index, bool value) async {
    try {
      await _updateTaskHelper(
        task: task,
        mutate: (draft) {
          final updated = List<CheckPoint>.from(draft.checkpoints);
          updated[index] = CheckPoint(name: updated[index].name, isDone: value);
          draft.checkpoints = updated;
        },
        description: '切换了任务"${task.name}"的检查点完成状态',
      );
    } catch (e) {
      throw TaskException('Failed to toggle checkpoint: ${e.toString()}');
    }
  }

  Future<void> renameCheckpoint(Task task, int index, String newName) async {
    try {
      TaskValidator.validateCheckpointName(newName);
      await _updateTaskHelper(
        task: task,
        mutate: (draft) {
          final updated = List<CheckPoint>.from(draft.checkpoints);
          updated[index] = CheckPoint(
            name: newName.trim(),
            isDone: updated[index].isDone,
          );
          draft.checkpoints = updated;
        },
        description: '重命名了任务"${task.name}"的检查点',
      );
    } catch (e) {
      throw TaskException('Failed to rename checkpoint: ${e.toString()}');
    }
  }

  Future<void> addCheckpoint(Task task) async {
    try {
      await _updateTaskHelper(
        task: task,
        mutate: (draft) {
          final updated = List<CheckPoint>.from(draft.checkpoints)
            ..add(CheckPoint());
          draft.checkpoints = updated;
        },
        description: '添加了任务"${task.name}"的检查点',
      );
    } catch (e) {
      throw TaskException('Failed to add checkpoint: ${e.toString()}');
    }
  }

  Future<void> removeCheckpoint(Task task, int index) async {
    try {
      await _updateTaskHelper(
        task: task,
        mutate: (draft) {
          final updated = List<CheckPoint>.from(draft.checkpoints)
            ..removeAt(index);
          draft.checkpoints = updated;
        },
        description: '移除了任务"${task.name}"的检查点',
      );
    } catch (e) {
      throw TaskException('Failed to remove checkpoint: ${e.toString()}');
    }
  }

  Future<int> createSubTask(
    Task parent, {
    String name = UIStrings.subTask,
  }) async {
    final task = await _createTask(
      name: name,
      parentTaskId: parent.id,
      checklistId: parent.checklistId,
    );
    return task.id;
  }

  Future<void> deleteSubTask(Task parent, int subTaskId) async {
    try {
      final subTask = await _taskRepository.selectById(subTaskId);
      if (subTask == null) {
        final newIds = List<int>.from(parent.subTaskIds)..remove(subTaskId);
        await _taskRepository.update(parent..subTaskIds = newIds);
        return;
      }
      await deleteTask(subTask);
    } catch (e) {
      throw TaskException('Failed to delete sub task: ${e.toString()}');
    }
  }

  Future<void> updateChecklist(Task task, int? newChecklistId) async {
    try {
      TaskValidator.validateChecklistId(newChecklistId);
      await _updateTaskHelper(
        task: task,
        mutate: (draft) => draft.checklistId = newChecklistId,
        description: '修改了任务"${task.name}"的清单归属',
      );
    } catch (e) {
      throw TaskException(
        'Failed to update task belonging box: ${e.toString()}',
      );
    }
  }

  Future<void> updateStartTime(
    Task task,
    DateTime? newStartTime, {
    bool? isAllDay,
  }) async {
    await updateTimeRange(task, newStartTime, task.endTime, isAllDay: isAllDay);
  }

  Future<void> updateEndTime(
    Task task,
    DateTime? newEndTime, {
    bool? isAllDay,
  }) async {
    await updateTimeRange(task, task.startTime, newEndTime, isAllDay: isAllDay);
  }

  Future<void> updateTimeRange(
    Task task,
    DateTime? newStartTime,
    DateTime? newEndTime, {
    bool? isAllDay,
  }) async {
    try {
      TaskValidator.validateTaskTimeRange(newStartTime, newEndTime);
      final nextIsAllDay = isAllDay ?? task.isAllDay;

      // If we are setting a new start time (moving from null to non-null), and it's not all day,
      // and notification is not already enabled, we default to enabling notification at task start time (0 minutes offset).
      final bool defaultEnabled =
          task.startTime == null && newStartTime != null && !nextIsAllDay;
      final nextNotificationEnabled =
          (task.notificationEnabled || defaultEnabled) &&
          newStartTime != null &&
          !nextIsAllDay;
      final nextReminderOffsetMinutes = nextNotificationEnabled
          ? (task.reminderOffsetMinutes ?? 0)
          : null;
      final nextReminderOffsets = nextNotificationEnabled
          ? (task.reminderOffsets.isNotEmpty
                ? task.reminderOffsets
                : [nextReminderOffsetMinutes ?? 0])
          : <int>[];
      _taskReminderService.validateTaskReminderConfiguration(
        notificationEnabled: nextNotificationEnabled,
        reminderOffsetMinutes: nextReminderOffsetMinutes,
        startTime: newStartTime,
        isAllDay: nextIsAllDay,
      );
      await _updateTaskHelper(
        task: task,
        mutate: (draft) {
          draft.time = newStartTime != null && newEndTime == null
              ? TaskTime(
                  endTime: newStartTime,
                  timezone: draft.time.timezone,
                  isAllDay: nextIsAllDay,
                  isFloating: draft.time.isFloating,
                )
              : TaskTime(
                  startTime: newStartTime,
                  endTime: newEndTime,
                  timezone: draft.time.timezone,
                  isAllDay: nextIsAllDay,
                  isFloating: draft.time.isFloating,
                );
          draft
            ..notificationEnabled = nextNotificationEnabled
            ..reminderOffsetMinutes = nextReminderOffsetMinutes
            ..reminderOffsets = nextReminderOffsets;
        },
        description:
            '${UIStrings.modifiedTimeRange}"${task.name}"${UIStrings.timeRangeSuffix}',
        syncReminder: true,
      );
    } catch (e) {
      throw TaskException('Failed to update task time range: ${e.toString()}');
    }
  }

  Future<void> updateTaskSchedule(
    Task task, {
    required TaskTime time,
    required RepeatPattern repeat,
    required bool notificationEnabled,
    List<int> reminderOffsets = const [],
    List<AllDayReminder> allDayReminders = const [],
  }) async {
    time.validate();
    if (notificationEnabled &&
        time.scheduleKind == TaskScheduleKind.unscheduled) {
      throw const TaskTimeDomainException('无排期任务不能启用时间提醒');
    }
    if (notificationEnabled && !time.isAllDay && reminderOffsets.isEmpty) {
      throw const TaskTimeDomainException('请至少设置一个提醒时间');
    }
    if (notificationEnabled && time.isAllDay && allDayReminders.isEmpty) {
      throw const TaskTimeDomainException('请至少设置一个全天提醒时间');
    }

    final old = task.copyWith(time: task.time.copyWith());
    try {
      task
        ..time = time
        ..rrule = repeat
        ..notificationEnabled = notificationEnabled
        ..reminderOffsets = List<int>.from(reminderOffsets)
        ..reminderOffsetMinutes = reminderOffsets.firstOrNull
        ..allDayReminders = allDayReminders.map((item) => item.copy()).toList();
      await _taskRepository.update(task);
      await _syncTaskReminder(task);
    } catch (error) {
      _restoreSchedule(task, old);
      try {
        await _taskRepository.update(task);
        await _syncTaskReminder(task);
      } catch (_) {
        // 保留原始错误；启动/前台 reconcile 会再次校准平台提醒。
      }
      throw TaskException('更新时间设置失败，已恢复原状态：$error');
    }
  }

  void _restoreSchedule(Task target, Task source) {
    target
      ..time = source.time.copyWith()
      ..rrule = source.rrule
      ..notificationEnabled = source.notificationEnabled
      ..reminderOffsetMinutes = source.reminderOffsetMinutes
      ..reminderOffsets = List<int>.from(source.reminderOffsets)
      ..allDayReminders = source.allDayReminders
          .map((item) => item.copy())
          .toList();
  }

  Future<void> clearTaskSchedule(Task task) async {
    try {
      await _updateTaskHelper(
        task: task,
        mutate: (draft) {
          draft
            ..startTime = null
            ..endTime = null
            ..rrule = const RepeatPattern.none()
            ..notificationEnabled = false
            ..reminderOffsetMinutes = null
            ..reminderOffsets = [];
        },
        description: '清除了任务"${task.name}"的日程安排',
        syncReminder: true,
      );
    } catch (e) {
      throw TaskException('Failed to clear task schedule: ${e.toString()}');
    }
  }

  Future<void> updateRRule(Task task, RepeatPattern? rrule) async {
    try {
      TaskValidator.validateRRule(rrule);
      await _updateTaskHelper(
        task: task,
        mutate: (draft) => draft.rrule = rrule ?? const RepeatPattern.none(),
        description: '修改了任务"${task.name}"的重复规则',
        syncReminder: true,
      );
    } catch (e) {
      throw TaskException('Failed to update task rrule: ${e.toString()}');
    }
  }

  Future<void> updateTaskReminder(
    Task task, {
    required bool enabled,
    int? offsetMinutes,
    List<int>? reminderOffsets,
  }) async {
    try {
      final nextReminderOffsetMinutes = enabled
          ? (offsetMinutes ??
                (reminderOffsets != null && reminderOffsets.isNotEmpty
                    ? reminderOffsets.first
                    : null))
          : null;
      final nextReminderOffsets = enabled
          ? (reminderOffsets ??
                (offsetMinutes != null ? [offsetMinutes] : <int>[]))
          : <int>[];
      _taskReminderService.validateTaskReminderConfiguration(
        notificationEnabled: enabled,
        reminderOffsetMinutes: nextReminderOffsetMinutes,
        startTime: task.startTime,
        isAllDay: task.isAllDay,
      );
      await _updateTaskHelper(
        task: task,
        mutate: (draft) {
          draft
            ..notificationEnabled = enabled
            ..reminderOffsetMinutes = nextReminderOffsetMinutes
            ..reminderOffsets = nextReminderOffsets;
        },
        description: '修改了任务"${task.name}"的提醒设置',
        syncReminder: true,
      );
    } catch (e) {
      throw TaskException('Failed to update task reminder: ${e.toString()}');
    }
  }

  Future<TaskMutationResult> deleteTask(Task task) async {
    try {
      final affected = await _taskRepository.softDeleteTree(
        task.id,
        DateTime.now(),
      );
      final warnings = <TaskMutationWarning>[];
      for (final deletedTask in affected) {
        try {
          await _taskReminderService.cancelReminder(deletedTask.id);
        } catch (error) {
          warnings.add(
            TaskMutationWarning(
              type: TaskMutationWarningType.reminderSync,
              message: '任务“${deletedTask.name}”的提醒取消失败：$error',
            ),
          );
        }
      }
      return TaskMutationResult(
        primaryTask: affected.isEmpty ? null : affected.first,
        affectedTasks: affected,
        warnings: warnings,
      );
    } catch (e) {
      throw TaskException('Failed to delete task: ${e.toString()}');
    }
  }

  Future<TaskMutationResult> deletePermanently(Task task) async {
    final removed = await _taskRepository.deleteTreePermanently(task.id);
    final warnings = await _cleanupAttachments(removed);
    return TaskMutationResult(
      primaryTask: removed.isEmpty ? null : removed.first,
      affectedTasks: removed,
      warnings: warnings,
    );
  }

  Future<TaskMutationResult> emptyTrash() async {
    final removed = await _taskRepository.emptyTrash();
    return TaskMutationResult(
      affectedTasks: removed,
      warnings: await _cleanupAttachments(removed),
    );
  }

  Future<List<TaskMutationWarning>> _cleanupAttachments(
    List<Task> removed,
  ) async {
    final warnings = <TaskMutationWarning>[];
    for (final removedTask in removed) {
      try {
        await _attachmentService.deleteAllAttachments(removedTask.id);
      } catch (error) {
        warnings.add(
          TaskMutationWarning(
            type: TaskMutationWarningType.attachmentCleanup,
            message: '任务“${removedTask.name}”的附件清理失败：$error',
          ),
        );
      }
    }
    return warnings;
  }

  Future<TaskMutationResult> restoreTask(Task task) async {
    final restored = await _taskRepository.restoreTree(
      task.id,
      checklistExists: _checklistExists,
    );
    final warnings = <TaskMutationWarning>[];
    for (final restoredTask in restored) {
      try {
        await _syncTaskReminder(restoredTask);
      } catch (error) {
        warnings.add(
          TaskMutationWarning(
            type: TaskMutationWarningType.reminderSync,
            message: '任务“${restoredTask.name}”的提醒恢复失败：$error',
          ),
        );
      }
    }
    return TaskMutationResult(
      primaryTask: restored.isEmpty ? null : restored.first,
      affectedTasks: restored,
      warnings: warnings,
    );
  }

  Future<void> associateMainTask(Task subTask, Task mainTask) async {
    try {
      if (subTask.parentTaskId != null && subTask.parentTaskId != mainTask.id) {
        await _updateParentTaskSubIds(
          subTask.parentTaskId!,
          subTask.id,
          isAdd: false,
        );
      }

      await _taskRepository.update(subTask..parentTaskId = mainTask.id);

      await _updateParentTaskSubIds(mainTask.id, subTask.id, isAdd: true);
    } catch (e) {
      throw TaskException('Failed to associate main task: ${e.toString()}');
    }
  }

  Future<Task?> copyTask(Task originalTask) async {
    try {
      final latest = await _taskRepository.selectById(originalTask.id);
      if (latest != null) {
        return await _copyTaskRecursively(latest, null);
      }
      return null;
    } catch (e) {
      throw TaskException('Failed to copy task: ${e.toString()}');
    }
  }

  Future<void> togglePin(Task task) async {
    try {
      await _updateTaskHelper(
        task: task,
        mutate: (draft) => draft.isPinned = !draft.isPinned,
        description: task.isPinned
            ? '取消了任务"${task.name}"的置顶'
            : '置顶了任务"${task.name}"',
      );
    } catch (e) {
      throw TaskException('Failed to toggle pin: ${e.toString()}');
    }
  }

  // ==================================================================
  // 业务私有辅助方法
  // ==================================================================

  Future<Task> _createTask({
    required String name,
    bool isAllDay = false,
    String description = '',
    DateTime? startTime,
    DateTime? endTime,
    int? parentTaskId,
    int? checklistId,
    int? columnId,
    int sortOrder = 0,
    RepeatPattern? rrule,
    bool notificationEnabled = false,
    int? reminderOffsetMinutes,
    List<int> reminderOffsets = const [],
    TaskPriority priority = TaskPriority.none,
    List<String> tags = const [],
    List<CheckPoint> checkpoints = const [],
    TaskTime? initialTime,
    List<AllDayReminder> allDayReminders = const [],
    DateTime? initialCreatedAt,
    DateTime? completedAt,
  }) async {
    try {
      TaskValidator.validateTaskName(name);
      TaskValidator.validateTaskDescription(description);
      TaskValidator.validateTaskTimeRange(startTime, endTime);
      TaskValidator.validateChecklistId(checklistId);
      TaskValidator.validateRRule(rrule);
      _taskReminderService.validateTaskReminderConfiguration(
        notificationEnabled: notificationEnabled,
        reminderOffsetMinutes: reminderOffsetMinutes,
        startTime: startTime,
        isAllDay: isAllDay,
      );

      final task = Task(
        name: name.trim(),
        isAllDay: isAllDay,
        description: description.trim(),
        startTime: startTime,
        endTime: endTime,
        parentTaskId: parentTaskId,
        checklistId: checklistId ?? AppConstants.defaultCheckList.id,
        columnId: parentTaskId == null ? columnId : null,
        sortOrder: sortOrder,
        rrule: rrule,
        notificationEnabled: notificationEnabled,
        reminderOffsetMinutes: reminderOffsetMinutes,
        reminderOffsets: reminderOffsets,
        priority: priority,
        tags: tags,
        checkpoints: checkpoints,
        initialTime: initialTime,
        allDayReminders: allDayReminders,
        initialCreatedAt: initialCreatedAt,
        completedAt: completedAt,
      );

      await _taskRepository.addTask(task);

      if (parentTaskId != null) {
        await _updateParentTaskSubIds(parentTaskId, task.id, isAdd: true);
      }

      await _syncTaskReminder(task);
      return task;
    } catch (e) {
      throw TaskException('Failed to create task: ${e.toString()}');
    }
  }

  Future<void> _updateTaskHelper({
    required Task task,
    required void Function(Task draft) mutate,
    required String description,
    bool syncReminder = false,
  }) async {
    mutate(task);
    await _taskRepository.update(task);
    if (syncReminder) {
      await _syncTaskReminder(task);
    }
  }

  Future<void> _createRecurringTask(Task task) async {
    final anchor = task.time.scheduleKind == TaskScheduleKind.range
        ? task.time.startTime
        : task.time.endTime;
    if (anchor == null) {
      return;
    }

    final durationType =
        task.rrule.type == RepeatType.minutely ||
        task.rrule.type == RepeatType.hourly;
    final wallAnchor = task.time.mode == TaskTimeMode.fixed
        ? _timeDomain.utcToWall(anchor, task.time.timezone)
        : anchor;
    final nextValue = task.rrule.nextOccurrenceAfter(
      durationType && task.time.mode == TaskTimeMode.fixed
          ? anchor.toUtc()
          : wallAnchor,
      durationType && task.time.mode == TaskTimeMode.fixed
          ? anchor.toUtc()
          : wallAnchor,
    );
    if (nextValue == null) {
      return;
    }

    final nextAnchor = task.time.mode == TaskTimeMode.fixed && !durationType
        ? _timeDomain.resolveAutomaticOccurrence(nextValue, task.time.timezone)
        : nextValue;
    final rangeDuration =
        task.time.startTime != null && task.time.endTime != null
        ? task.time.endTime!.difference(task.time.startTime!)
        : Duration.zero;
    final nextTime = task.time.scheduleKind == TaskScheduleKind.deadline
        ? TaskTime(
            endTime: nextAnchor,
            timezone: task.time.timezone,
            isAllDay: task.isAllDay,
            isFloating: task.time.isFloating,
          )
        : TaskTime(
            startTime: nextAnchor,
            endTime: nextAnchor.add(rangeDuration),
            timezone: task.time.timezone,
            isAllDay: task.isAllDay,
            isFloating: task.time.isFloating,
          );

    final newRecurring = Task(
      name: task.name,
      isAllDay: task.isAllDay,
      description: task.description,
      checkpoints: task.checkpoints
          .map((c) => CheckPoint(name: c.name))
          .toList(),
      initialTime: nextTime,
      parentTaskId: task.parentTaskId,
      subTaskIds: List<int>.from(task.subTaskIds),
      checklistId: task.checklistId,
      columnId: task.columnId,
      sortOrder: task.sortOrder,
      rrule: task.rrule,
      notificationEnabled: task.notificationEnabled,
      reminderOffsetMinutes: task.reminderOffsetMinutes,
      reminderOffsets: List.from(task.reminderOffsets),
      allDayReminders: task.allDayReminders.map((item) => item.copy()).toList(),
    );

    await _taskRepository.addTask(newRecurring);
    await _syncTaskReminder(newRecurring);
  }

  Future<void> _updateParentTaskSubIds(
    int parentTaskId,
    int subTaskId, {
    required bool isAdd,
  }) async {
    final parentTask = await _taskRepository.selectById(parentTaskId);
    if (parentTask == null) {
      return;
    }

    final newIds = List<int>.from(parentTask.subTaskIds);
    if (isAdd) {
      if (!newIds.contains(subTaskId)) {
        newIds.add(subTaskId);
      }
    } else {
      newIds.remove(subTaskId);
    }
    await _taskRepository.update(parentTask..subTaskIds = newIds);
  }

  Future<Task> _copyTaskRecursively(
    Task originalTask,
    int? newParentTaskId,
  ) async {
    final copiedTask = Task(
      name: '${originalTask.name} (副本)',
      isAllDay: originalTask.isAllDay,
      description: originalTask.description,
      checkpoints: originalTask.checkpoints
          .map((checkpoint) => CheckPoint(name: checkpoint.name))
          .toList(),
      startTime: originalTask.startTime,
      endTime: originalTask.endTime,
      parentTaskId: newParentTaskId,
      subTaskIds: [],
      checklistId: originalTask.checklistId,
      rrule: originalTask.rrule,
      notificationEnabled: originalTask.notificationEnabled,
      reminderOffsetMinutes: originalTask.reminderOffsetMinutes,
      reminderOffsets: List.from(originalTask.reminderOffsets),
    );

    await _taskRepository.addTask(copiedTask);
    await _syncTaskReminder(copiedTask);

    final newSubTaskIds = <int>[];
    for (final subTaskId in originalTask.subTaskIds) {
      final subTask = await _taskRepository.selectById(subTaskId);
      if (subTask == null) {
        continue;
      }
      final copiedSubTask = await _copyTaskRecursively(subTask, copiedTask.id);
      newSubTaskIds.add(copiedSubTask.id);
    }

    await _taskRepository.update(copiedTask..subTaskIds = newSubTaskIds);
    return copiedTask;
  }

  Future<void> _syncTaskReminder(Task task) async {
    await _taskReminderService.syncReminder(task);
  }
}
