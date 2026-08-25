import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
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
}
