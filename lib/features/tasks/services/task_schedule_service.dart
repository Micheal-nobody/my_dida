import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_mutation_support.dart';
import 'package:my_dida/features/tasks/services/task_schedule_manager.dart';

class TaskScheduleService extends TaskMutationSupport {
  TaskScheduleService(super.taskRepository, this.scheduleManager);

  final TaskScheduleManager scheduleManager;

  Future<TaskSchedule> scheduleOf(int taskId) async =>
      scheduleManager.scheduleOf(await load(taskId));

  Future<TaskMutationResult> reschedule(
    int taskId,
    TaskSchedule schedule, {
    int? expectedRevision,
  }) async {
    final task = await load(taskId, expectedRevision: expectedRevision);
    return scheduleManager.apply(task, schedule);
  }

  Future<TaskMutationResult> skipCurrentOccurrence(
    int taskId, {
    int? expectedRevision,
  }) async {
    final task = await load(taskId, expectedRevision: expectedRevision);
    final anchor = task.scheduleAnchor;
    if (task.rrule.isNone) {
      throw StateError('仅循环任务支持跳过本次');
    }
    if (anchor == null) {
      throw StateError('循环任务缺少排期时间');
    }
    final nextAnchor = task.rrule.nextOccurrenceAfter(anchor, anchor);
    if (nextAnchor == null) {
      throw StateError('没有可跳过的下一周期');
    }

    final duration = task.startTime != null && task.endTime != null
        ? task.endTime!.difference(task.startTime!)
        : Duration.zero;
    final nextTime = task.time.scheduleKind == TaskScheduleKind.point
        ? TaskTime(startTime: nextAnchor, isAllDay: task.isAllDay)
        : TaskTime(
            startTime: nextAnchor,
            endTime: nextAnchor.add(duration),
            isAllDay: task.isAllDay,
          );
    final schedule = await scheduleManager.scheduleOf(task);
    return scheduleManager.apply(task, schedule.copyWith(time: nextTime));
  }
}
