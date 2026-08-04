import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_mutation_support.dart';
import 'package:my_dida/features/tasks/services/task_schedule_manager.dart';

class TaskScheduleService extends TaskMutationSupport {
  TaskScheduleService(TaskRepository taskRepository, this.scheduleManager)
    : super(taskRepository);

  final TaskScheduleManager scheduleManager;

  Future<TaskMutationResult> reschedule(
    int taskId,
    TaskSchedule schedule, {
    int? expectedRevision,
  }) async {
    final task = await load(taskId, expectedRevision: expectedRevision);
    return scheduleManager.apply(task, schedule);
  }
}
