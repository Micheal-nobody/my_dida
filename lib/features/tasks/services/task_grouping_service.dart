import 'package:flutter/foundation.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_group.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/smart_list_membership.dart';
import 'package:my_dida/features/tasks/services/task_classification_service.dart';
import 'package:my_dida/features/tasks/services/task_organization_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_service.dart';

sealed class TaskGroupTarget {
  const TaskGroupTarget();
}

class PinnedTaskGroup extends TaskGroupTarget {
  const PinnedTaskGroup();
}

class PriorityTaskGroup extends TaskGroupTarget {
  const PriorityTaskGroup(this.priority);

  final TaskPriority priority;
}

class TagTaskGroup extends TaskGroupTarget {
  const TagTaskGroup(this.tag);

  final String? tag;
}

class ChecklistTaskGroup extends TaskGroupTarget {
  const ChecklistTaskGroup(this.checklistId, {this.columnId, this.index = 0});

  final int checklistId;
  final int? columnId;
  final int index;
}

class DateTaskGroup extends TaskGroupTarget {
  const DateTaskGroup(this.dayOffset);

  final int? dayOffset;
}

class TaskGroupingService {
  TaskGroupingService({
    required this.taskRepository,
    required this.classificationService,
    required this.organizationService,
    required this.scheduleService,
  });

  final TaskRepository taskRepository;
  final TaskClassificationService classificationService;
  final TaskOrganizationService organizationService;
  final TaskScheduleService scheduleService;

  TaskGroupTarget resolveTarget({
    required TaskGroupKey key,
    required int currentChecklistId,
    int index = 0,
  }) => switch (key) {
    PinnedGroupKey() => const PinnedTaskGroup(),
    PriorityGroupKey(:final priority) => PriorityTaskGroup(priority),
    TagGroupKey(:final tag) => TagTaskGroup(tag),
    ChecklistGroupKey(:final checklistId) => ChecklistTaskGroup(checklistId),
    AllTasksGroupKey() ||
    UngroupedGroupKey() => ChecklistTaskGroup(currentChecklistId, index: index),
    ColumnGroupKey(:final columnId) => ChecklistTaskGroup(
      currentChecklistId,
      columnId: columnId,
      index: index,
    ),
    DateGroupKey(:final bucket) => DateTaskGroup(dateOffsetOf(bucket)),
  };

  @visibleForTesting
  static int? dateOffsetOf(TaskDateBucket bucket) => switch (bucket) {
    TaskDateBucket.overdue || TaskDateBucket.earlier => -1,
    TaskDateBucket.today => 0,
    TaskDateBucket.tomorrow => 1,
    TaskDateBucket.nextSevenDays => 2,
    TaskDateBucket.later => 7,
    TaskDateBucket.none => null,
  };

  Future<TaskMutationResult> move(int taskId, TaskGroupTarget target) async {
    final task = await taskRepository.selectById(taskId);
    if (task == null) throw StateError('任务不存在：$taskId');
    if (target is PinnedTaskGroup) {
      return organizationService.setPinned(taskId, true);
    }
    await organizationService.setPinned(taskId, false);
    if (target is PriorityTaskGroup) {
      return classificationService.setPriority(taskId, target.priority);
    }
    if (target is TagTaskGroup) {
      final tags = target.tag == null
          ? <String>[]
          : <String>[
              target.tag!,
              ...task.tags.where((tag) => tag != target.tag),
            ];
      return classificationService.replaceTags(taskId, tags);
    }
    if (target is ChecklistTaskGroup) {
      return organizationService.moveTree(
        taskId,
        targetChecklistId: target.checklistId,
        targetColumnId: target.columnId,
        targetIndex: target.index,
      );
    }
    final dateTarget = target as DateTaskGroup;
    if (dateTarget.dayOffset == null) {
      return scheduleService.reschedule(
        taskId,
        TaskSchedule.unscheduled(),
        expectedRevision: task.revision,
      );
    }
    final now = DateTime.now();
    final targetDay = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(Duration(days: dateTarget.dayOffset!));
    final anchor = task.scheduleAnchor;
    final time = anchor == null
        ? TaskTime(startTime: targetDay, isAllDay: true)
        : task.time.copyWith(
            startTime: task.startTime?.add(
              targetDay.difference(
                DateTime(anchor.year, anchor.month, anchor.day),
              ),
            ),
            endTime: task.endTime?.add(
              targetDay.difference(
                DateTime(anchor.year, anchor.month, anchor.day),
              ),
            ),
          );
    final schedule = await scheduleService.scheduleOf(taskId);
    return scheduleService.reschedule(
      taskId,
      schedule.copyWith(time: time),
      expectedRevision: task.revision,
    );
  }
}
