import 'dart:convert';

import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/checklist/services/checklist_lifecycle_manager.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/repositories/habit_check_in_record_repository.dart';
import 'package:my_dida/features/habits/repositories/habit_repository.dart';
import 'package:my_dida/features/habits/services/habit_lifecycle_manager.dart';
import 'package:my_dida/features/operation_undo/models/operation.dart';
import 'package:my_dida/features/operation_undo/providers/operation_stack_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_command.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_lifecycle_manager.dart';

class UndoableChecklistLifecycleManager implements ChecklistLifecycleManager {
  UndoableChecklistLifecycleManager(
    this._delegate,
    this._checklistRepository,
    this._taskRepository,
    this._operationStack,
  );

  final ChecklistLifecycleManager _delegate;
  final ChecklistRepository _checklistRepository;
  final TaskRepository _taskRepository;
  final OperationStackProvider _operationStack;

  @override
  Future<Checklist> createChecklist(String name, int colorValue) async {
    final checklist = await _delegate.createChecklist(name, colorValue);
    await _operationStack.addOperation(
      Operation.createAddChecklistOperation(checklist),
    );
    return checklist;
  }

  @override
  Future<void> updateChecklist(Checklist checklist) async {
    final oldChecklist = await _checklistRepository.selectById(checklist.id);
    await _delegate.updateChecklist(checklist);
    if (oldChecklist != null) {
      await _operationStack.addOperation(
        Operation.createUpdateChecklistOperation(
          oldChecklist,
          checklist,
          '修改了清单"${checklist.name}"的配置',
        ),
      );
    }
  }

  @override
  Future<void> deleteChecklist(int id, {required String name}) async {
    final checklist = await _checklistRepository.selectById(id);
    if (checklist == null) {
      await _delegate.deleteChecklist(id, name: name);
      return;
    }
    final affectedTasks = await _taskRepository.getTasksByChecklistId(id);
    final affectedTaskIds = affectedTasks.map((t) => t.id).toList();

    await _delegate.deleteChecklist(id, name: name);

    await _operationStack.addOperation(
      Operation.createDeleteChecklistOperation(checklist, affectedTaskIds),
    );
  }
}

class UndoableHabitLifecycleManager implements HabitLifecycleManager {
  UndoableHabitLifecycleManager(
    this._delegate,
    this._habitRepository,
    this._recordRepository,
    this._operationStack,
  );

  final HabitLifecycleManager _delegate;
  final HabitRepository _habitRepository;
  final HabitCheckInRecordRepository _recordRepository;
  final OperationStackProvider _operationStack;

  @override
  Future<void> addHabit(Habit habit) async {
    await _delegate.addHabit(habit);
    final operation = Operation.createAddHabitOperation(habit);
    await _operationStack.addOperation(operation);
  }

  @override
  Future<void> updateHabit(Habit habit) async {
    final oldHabit = await _habitRepository.getHabitById(habit.id);
    await _delegate.updateHabit(habit);
    if (oldHabit != null) {
      final operation = Operation.createUpdateHabitOperation(
        oldHabit,
        habit,
        '更新了习惯"${habit.name}"',
      );
      await _operationStack.addOperation(operation);
    }
  }

  @override
  Future<void> deleteHabit(int id) async {
    final habit = await _habitRepository.getHabitById(id);
    if (habit == null) {
      await _delegate.deleteHabit(id);
      return;
    }
    final records = await _recordRepository.getRecordsByHabitId(id);
    final operation = Operation(
      type: OperationType.delete,
      target: OperationTarget.habit,
      timestamp: DateTime.now(),
      description: '删除了习惯"${habit.name}"',
      targetId: habit.id,
      previousData: jsonEncode({
        'habit': habit.toJson(),
        'records': records.map((r) => r.toJson()).toList(),
      }),
    );
    await _delegate.deleteHabit(id);
    await _operationStack.addOperation(operation);
  }

  static Operation _createCheckInOperation(Habit habit) => Operation(
    type: OperationType.update,
    target: OperationTarget.habit,
    timestamp: DateTime.now(),
    description: '完成了习惯"${habit.name}"的打卡',
    targetId: habit.id,
    previousData: jsonEncode(habit.toJson()),
    newData: jsonEncode(
      (Habit(
        name: habit.name,
        icon: habit.icon,
        remindTime: habit.remindTime,
        checkInCount: habit.checkInCount,
        currentCheckInCount: habit.currentCheckInCount + 1,
        startDate: habit.startDate,
        totalCheckInCount: habit.totalCheckInCount + 1,
        longestContinuousCheckInDays: habit.longestContinuousCheckInDays,
        rrule: habit.rrule,
      )..id = habit.id).toJson(),
    ),
  );

  @override
  Future<void> checkIn(Habit habit, {double? value}) async {
    final operation = _createCheckInOperation(habit);
    await _delegate.checkIn(habit, value: value);
    await _operationStack.addOperation(operation);
  }

  @override
  Future<void> skipToday(Habit habit) async {
    final oldHabit = Habit.fromJson(habit.toJson());
    await _delegate.skipToday(habit);
    final operation = Operation(
      type: OperationType.update,
      target: OperationTarget.habit,
      timestamp: DateTime.now(),
      description: '跳过了习惯"${habit.name}"',
      targetId: habit.id,
      previousData: jsonEncode(oldHabit.toJson()),
      newData: jsonEncode(habit.toJson()),
    );
    await _operationStack.addOperation(operation);
  }

  @override
  Future<void> resetTodayCheckInCounts() async {
    await _delegate.resetTodayCheckInCounts();
  }

  @override
  Future<void> undoLastCheckIn(Habit habit) async {
    await _delegate.undoLastCheckIn(habit);
  }

  @override
  Future<void> undoAllCheckIns(Habit habit) async {
    await _delegate.undoAllCheckIns(habit);
  }

  @override
  Future<void> archiveHabit(int id) async {
    final habit = await _habitRepository.getHabitById(id);
    if (habit != null) {
      final oldHabit = Habit.fromJson(habit.toJson());
      await _delegate.archiveHabit(id);
      final updated = await _habitRepository.getHabitById(id);
      if (updated != null) {
        final operation = Operation(
          type: OperationType.update,
          target: OperationTarget.habit,
          timestamp: DateTime.now(),
          description: '归档了习惯"${habit.name}"',
          targetId: habit.id,
          previousData: jsonEncode(oldHabit.toJson()),
          newData: jsonEncode(updated.toJson()),
        );
        await _operationStack.addOperation(operation);
      }
    }
  }

  @override
  Future<void> unarchiveHabit(int id) async {
    final habit = await _habitRepository.getHabitById(id);
    if (habit != null) {
      final oldHabit = Habit.fromJson(habit.toJson());
      await _delegate.unarchiveHabit(id);
      final updated = await _habitRepository.getHabitById(id);
      if (updated != null) {
        final operation = Operation(
          type: OperationType.update,
          target: OperationTarget.habit,
          timestamp: DateTime.now(),
          description: '激活了习惯"${habit.name}"',
          targetId: habit.id,
          previousData: jsonEncode(oldHabit.toJson()),
          newData: jsonEncode(updated.toJson()),
        );
        await _operationStack.addOperation(operation);
      }
    }
  }

  @override
  Future<void> reorderHabits(List<Habit> reorderedHabits) async {
    await _delegate.reorderHabits(reorderedHabits);
  }
}

class UndoableTaskLifecycleManager implements TaskLifecycleManager {
  UndoableTaskLifecycleManager(
    this._delegate,
    this._taskRepository,
    this._operationStack,
  );

  final TaskLifecycleManager _delegate;
  final TaskRepository _taskRepository;
  final OperationStackProvider _operationStack;

  @override
  Future<dynamic> execute(TaskCommand op) async {
    if (op is AddTask) {
      return addTask(op.task);
    } else if (op is UpdateTaskIsDone) {
      await updateTaskIsDone(op.task, op.value);
    } else if (op is UpdatePriority) {
      await updatePriority(op.task, op.newPriority);
    } else if (op is UpdateTags) {
      await updateTags(op.task, op.newTags);
    } else if (op is UpdateTitle) {
      await updateTitle(op.task, op.newTitle);
    } else if (op is UpdateDescription) {
      await updateDescription(op.task, op.newDesc);
    } else if (op is ToggleCheckpoint) {
      await toggleCheckpoint(op.task, op.index, op.value);
    } else if (op is RenameCheckpoint) {
      await renameCheckpoint(op.task, op.index, op.newName);
    } else if (op is AddCheckpoint) {
      await addCheckpoint(op.task);
    } else if (op is RemoveCheckpoint) {
      await removeCheckpoint(op.task, op.index);
    } else if (op is CreateSubTask) {
      return createSubTask(op.task, name: op.name);
    } else if (op is DeleteSubTask) {
      await deleteSubTask(op.task, op.subTaskId);
    } else if (op is UpdateChecklist) {
      await updateChecklist(op.task, op.newChecklistId);
    } else if (op is UpdateStartTime) {
      await updateStartTime(op.task, op.newStartTime, isAllDay: op.isAllDay);
    } else if (op is UpdateEndTime) {
      await updateEndTime(op.task, op.newEndTime, isAllDay: op.isAllDay);
    } else if (op is UpdateTimeRange) {
      await updateTimeRange(
        op.task,
        op.newStartTime,
        op.newEndTime,
        isAllDay: op.isAllDay,
      );
    } else if (op is ClearTaskSchedule) {
      await clearTaskSchedule(op.task);
    } else if (op is UpdateRRule) {
      await updateRRule(op.task, op.rrule);
    } else if (op is UpdateTaskReminder) {
      await updateTaskReminder(
        op.task,
        enabled: op.enabled,
        offsetMinutes: op.offsetMinutes,
        reminderOffsets: op.reminderOffsets,
      );
    } else if (op is DeleteTask) {
      await deleteTask(op.task);
    } else if (op is DeletePermanently) {
      await deletePermanently(op.task);
    } else if (op is RestoreTask) {
      await restoreTask(op.task);
    } else if (op is AssociateMainTask) {
      await associateMainTask(op.task, op.mainTask);
    } else if (op is CopyTask) {
      await copyTask(op.task);
    }
  }

  @override
  Future<Task> addTask(Task newTask) async {
    final result = await _delegate.addTask(newTask);
    await _operationStack.addOperation(
      Operation.createAddTaskOperation(result),
    );
    return result;
  }

  @override
  Future<void> updateTaskIsDone(Task task, bool value) async {
    final oldTask = task.copyWith();
    await _delegate.updateTaskIsDone(task, value);
    final newTask = task.copyWith(isDone: value);
    final description = value
        ? '${UIStrings.completedTask}"${task.name}"'
        : '${UIStrings.cancelledTaskCompletion}"${task.name}"${UIStrings.completionStatus}';

    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(oldTask, newTask, description),
    );
  }

  @override
  Future<void> updatePriority(Task task, TaskPriority newPriority) async {
    final oldTask = task.copyWith();
    await _delegate.updatePriority(task, newPriority);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '修改了任务"${task.name}"的优先级',
      ),
    );
  }

  @override
  Future<void> updateTags(Task task, List<String> newTags) async {
    final oldTask = task.copyWith();
    await _delegate.updateTags(task, newTags);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '修改了任务"${task.name}"的标签',
      ),
    );
  }

  @override
  Future<void> updateTitle(Task task, String newTitle) async {
    final oldTask = task.copyWith();
    await _delegate.updateTitle(task, newTitle);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '${UIStrings.modifiedTaskTitle}"${newTitle.trim()}"',
      ),
    );
  }

  @override
  Future<void> updateDescription(Task task, String newDesc) async {
    final oldTask = task.copyWith();
    await _delegate.updateDescription(task, newDesc);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '${UIStrings.modifiedTaskDescription}"${task.name}"${UIStrings.descriptionSuffix}',
      ),
    );
  }

  @override
  Future<void> toggleCheckpoint(Task task, int index, bool value) async {
    final oldTask = task.copyWith();
    await _delegate.toggleCheckpoint(task, index, value);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '切换了任务"${task.name}"的检查点完成状态',
      ),
    );
  }

  @override
  Future<void> renameCheckpoint(Task task, int index, String newName) async {
    final oldTask = task.copyWith();
    await _delegate.renameCheckpoint(task, index, newName);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '重命名了任务"${task.name}"的检查点',
      ),
    );
  }

  @override
  Future<void> addCheckpoint(Task task) async {
    final oldTask = task.copyWith();
    await _delegate.addCheckpoint(task);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '添加了任务"${task.name}"的检查点',
      ),
    );
  }

  @override
  Future<void> removeCheckpoint(Task task, int index) async {
    final oldTask = task.copyWith();
    await _delegate.removeCheckpoint(task, index);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '移除了任务"${task.name}"的检查点',
      ),
    );
  }

  @override
  Future<int> createSubTask(
    Task parent, {
    String name = UIStrings.subTask,
  }) async {
    final subTaskId = await _delegate.createSubTask(parent, name: name);
    final subTask = await _taskRepository.selectById(subTaskId);
    if (subTask != null) {
      await _operationStack.addOperation(
        Operation.createAddTaskOperation(subTask),
      );
    }
    return subTaskId;
  }

  @override
  Future<void> deleteSubTask(Task parent, int subTaskId) async {
    final subTask = await _taskRepository.selectById(subTaskId);
    if (subTask != null) {
      await _operationStack.addOperation(
        Operation.createDeleteTaskOperation(subTask),
      );
    }
    await _delegate.deleteSubTask(parent, subTaskId);
  }

  @override
  Future<void> updateChecklist(Task task, int? newChecklistId) async {
    final oldTask = task.copyWith();
    await _delegate.updateChecklist(task, newChecklistId);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '修改了任务"${task.name}"的清单归属',
      ),
    );
  }

  @override
  Future<void> updateStartTime(
    Task task,
    DateTime? newStartTime, {
    bool? isAllDay,
  }) async {
    final oldTask = task.copyWith();
    await _delegate.updateStartTime(task, newStartTime, isAllDay: isAllDay);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '${UIStrings.modifiedTimeRange}"${task.name}"${UIStrings.timeRangeSuffix}',
      ),
    );
  }

  @override
  Future<void> updateEndTime(
    Task task,
    DateTime? newEndTime, {
    bool? isAllDay,
  }) async {
    final oldTask = task.copyWith();
    await _delegate.updateEndTime(task, newEndTime, isAllDay: isAllDay);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '${UIStrings.modifiedTimeRange}"${task.name}"${UIStrings.timeRangeSuffix}',
      ),
    );
  }

  @override
  Future<void> updateTimeRange(
    Task task,
    DateTime? newStartTime,
    DateTime? newEndTime, {
    bool? isAllDay,
  }) async {
    final oldTask = task.copyWith();
    await _delegate.updateTimeRange(
      task,
      newStartTime,
      newEndTime,
      isAllDay: isAllDay,
    );
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '${UIStrings.modifiedTimeRange}"${task.name}"${UIStrings.timeRangeSuffix}',
      ),
    );
  }

  @override
  Future<void> clearTaskSchedule(Task task) async {
    final oldTask = task.copyWith();
    await _delegate.clearTaskSchedule(task);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '清除了任务"${task.name}"的日程安排',
      ),
    );
  }

  @override
  Future<void> updateRRule(Task task, RepeatPattern? rrule) async {
    final oldTask = task.copyWith();
    await _delegate.updateRRule(task, rrule);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '修改了任务"${task.name}"的重复规则',
      ),
    );
  }

  @override
  Future<void> updateTaskReminder(
    Task task, {
    required bool enabled,
    int? offsetMinutes,
    List<int>? reminderOffsets,
  }) async {
    final oldTask = task.copyWith();
    await _delegate.updateTaskReminder(
      task,
      enabled: enabled,
      offsetMinutes: offsetMinutes,
      reminderOffsets: reminderOffsets,
    );
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldTask,
        task.copyWith(),
        '修改了任务"${task.name}"的提醒设置',
      ),
    );
  }

  @override
  Future<void> deleteTask(Task task) async {
    await _operationStack.addOperation(
      Operation.createDeleteTaskOperation(task),
    );
    await _delegate.deleteTask(task);
  }

  @override
  Future<void> deletePermanently(Task task) async {
    await _delegate.deletePermanently(task);
    await _operationStack.deleteOperationsByTarget(
      OperationTarget.task,
      task.id,
    );
  }

  @override
  Future<void> restoreTask(Task task) async {
    final op = await _operationStack.getDeleteOperationByTargetId(
      OperationTarget.task,
      task.id,
    );
    if (op != null) {
      await _operationStack.undoOperation(op);
    } else {
      await _delegate.restoreTask(task);
    }
  }

  @override
  Future<void> associateMainTask(Task subTask, Task mainTask) async {
    final oldSubTask = subTask.copyWith();
    await _delegate.associateMainTask(subTask, mainTask);
    await _operationStack.addOperation(
      Operation.createUpdateTaskOperation(
        oldSubTask,
        subTask.copyWith(),
        '关联了任务"${subTask.name}"的主任务',
      ),
    );
  }

  @override
  Future<Task?> copyTask(Task originalTask) async {
    final result = await _delegate.copyTask(originalTask);
    if (result != null) {
      await _operationStack.addOperation(
        Operation.createAddTaskOperation(result),
      );
    }
    return result;
  }

  @override
  Future<void> togglePin(Task task) async {
    await _delegate.togglePin(task);
  }
}
