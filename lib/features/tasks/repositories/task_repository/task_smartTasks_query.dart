import 'package:isar_community/isar.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/utils/time_utils.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';

mixin TaskSmartTasksQuery {
  IsarCollection<Task> get collection;

  final TaskScheduleDomain _smartListScheduleDomain = TaskScheduleDomain();

  Future<int> getTasksCount1({
    TaskVisibleRange range = TaskVisibleRange.undone,
    int? checklistId,
  }) async {
    final bool? isDone;
    switch (range) {
      case TaskVisibleRange.undone:
        isDone = false;
        break;
      case TaskVisibleRange.done:
        isDone = true;
        break;
      case TaskVisibleRange.all:
        isDone = null;
        break;
    }

    return getTasksCount(checklistId: checklistId, isDone: isDone);
  }

  Future<int> getTasksCount({
    DateTime? start,
    DateTime? end,
    bool? isDone,
    int? checklistId,
    DateTime? earliestAnchorDate,
  }) async {
    QueryBuilder<Task, Task, QAfterFilterCondition> query = collection
        .where()
        .filter()
        .deletedAtIsNull()
        .and()
        .idGreaterThan(0);
    if (isDone != null) {
      query = isDone ? query.completedAtIsNotNull() : query.completedAtIsNull();
    }
    if (checklistId != null) {
      query = query.checklistIdEqualTo(checklistId);
    }
    if (start == null || end == null) return query.count();
    Iterable<Task> tasks = (await query.findAll()).where(
      (task) => _overlaps(task, start, end),
    );
    if (earliestAnchorDate != null) {
      final earliest = DateTimeUtils.startOfDay(earliestAnchorDate);
      tasks = tasks.where((task) {
        final anchor = task.scheduleAnchor;
        if (anchor == null) return false;
        return !DateTime(
          anchor.year,
          anchor.month,
          anchor.day,
        ).isBefore(earliest);
      });
    }
    return tasks.length;
  }

  bool _overlaps(Task task, DateTime start, DateTime end) {
    return _smartListScheduleDomain.overlapsDateRange(
      TaskSchedule.fromTask(task),
      start,
      end,
    );
  }

  Future<Map<int, int>> smartListCounts() async => {
    AppConstants.todayCheckList.id: await getTodayTasksCount(),
    AppConstants.tomorrowCheckList.id: await getTomorrowTasksCount(),
    AppConstants.nextSevenDaysCheckList.id: await getNext7DaysTasksCount(),
    AppConstants.allCheckList.id: await getAllIncompleteTasksCount(),
    AppConstants.completedCheckList.id: await getAllCompletedTasksCount(),
    AppConstants.trashCheckList.id: await getTrashTasksCount(),
  };

  Future<int> getTodayTasksCount() async {
    final todayRange = DateTimeUtils.getTodayRange();
    // 从极早日期开始，既包含今天，也包含所有已过期任务
    return getTasksCount(
      start: DateTime(1970),
      end: todayRange.end,
      isDone: false,
    );
  }

  Future<int> getTomorrowTasksCount() async {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final tomorrowRange = DateTimeUtils.getDateRange(tomorrow, tomorrow);
    return getTasksCount(
      start: tomorrowRange.start,
      end: tomorrowRange.end,
      isDone: false,
      earliestAnchorDate: DateTime.now(),
    );
  }

  Future<int> getNext7DaysTasksCount() async {
    final now = DateTime.now();
    final end = now.add(const Duration(days: 6));
    final range = DateTimeUtils.getDateRange(now, end);
    return getTasksCount(
      start: range.start,
      end: range.end,
      isDone: false,
      earliestAnchorDate: DateTime.now(),
    );
  }

  Future<int> getAllIncompleteTasksCount() async =>
      getTasksCount(isDone: false);

  Future<int> getAllCompletedTasksCount() async => getTasksCount(isDone: true);

  Future<int> getTrashTasksCount() async =>
      collection.where().filter().deletedAtIsNotNull().count();
}
