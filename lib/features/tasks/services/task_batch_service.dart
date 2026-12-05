import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_classification_service.dart';
import 'package:my_dida/features/tasks/services/task_organization_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_service.dart';
import 'package:my_dida/features/tasks/services/task_trash_service.dart';

class TaskBatchException implements Exception {
  const TaskBatchException(this.messages);

  final List<String> messages;

  @override
  String toString() => messages.join('；');
}

class TaskBatchService {
  const TaskBatchService({
    required this.classificationService,
    required this.scheduleService,
    required this.organizationService,
    required this.trashService,
  });

  final TaskClassificationService classificationService;
  final TaskScheduleService scheduleService;
  final TaskOrganizationService organizationService;
  final TaskTrashService trashService;

  Future<void> changeDate(List<Task> tasks, DateTime date) =>
      _run(tasks, (task) async {
        final schedule = await scheduleService.scheduleOf(task.id);
        return scheduleService.reschedule(
          task.id,
          schedule.copyWith(time: _timeOnDate(task.time, date)),
          expectedRevision: task.revision,
        );
      });

  Future<void> setPriority(List<Task> tasks, TaskPriority priority) => _run(
    tasks,
    (task) => classificationService.setPriority(
      task.id,
      priority,
      expectedRevision: task.revision,
    ),
  );

  Future<void> replaceTags(List<Task> tasks, List<String> tags) => _run(
    tasks,
    (task) => classificationService.replaceTags(
      task.id,
      tags,
      expectedRevision: task.revision,
    ),
  );

  Future<void> moveToChecklist(
    List<Task> tasks, {
    required int targetChecklistId,
    int? targetColumnId,
  }) => _run(
    _rootTasks(tasks),
    (task) => organizationService.moveTree(
      task.id,
      targetChecklistId: targetChecklistId,
      targetColumnId: targetColumnId,
    ),
  );

  Future<void> delete(List<Task> tasks, {required bool permanently}) => _run(
    _rootTasks(tasks),
    (task) => permanently
        ? trashService.deletePermanently(task.id)
        : trashService.moveToTrash(task.id),
  );

  List<Task> _rootTasks(List<Task> tasks) {
    final selectedIds = tasks.map((task) => task.id).toSet();
    return tasks
        .where(
          (task) =>
              task.parentTaskId == null ||
              !selectedIds.contains(task.parentTaskId),
        )
        .toList(growable: false);
  }

  TaskTime _timeOnDate(TaskTime time, DateTime date) {
    final start = time.startTime;
    if (start == null) {
      return TaskTime(
        startTime: DateTime(date.year, date.month, date.day),
        isAllDay: true,
      );
    }

    final dayDelta = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
    final end = time.endTime;
    return time.copyWith(
      startTime: _addCalendarDays(start, dayDelta),
      endTime: end == null ? null : _addCalendarDays(end, dayDelta),
    );
  }

  DateTime _addCalendarDays(DateTime value, int days) => DateTime(
    value.year,
    value.month,
    value.day + days,
    value.hour,
    value.minute,
    value.second,
    value.millisecond,
    value.microsecond,
  );

  Future<void> _run(
    Iterable<Task> tasks,
    Future<Object?> Function(Task task) operation,
  ) async {
    final errors = <String>[];
    for (final task in tasks) {
      try {
        await operation(task);
      } on Object catch (error) {
        errors.add('任务“${task.name}”：$error');
      }
    }
    if (errors.isNotEmpty) throw TaskBatchException(errors);
  }
}
