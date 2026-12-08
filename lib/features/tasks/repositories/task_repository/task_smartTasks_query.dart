import 'package:isar_community/isar.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/services/smart_list_membership.dart';

mixin TaskSmartTasksQuery {
  IsarCollection<Task> get collection;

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

  Future<int> getTasksCount({bool? isDone, int? checklistId}) async {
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
    return query.count();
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
    final tasks = await _incompleteActiveTasks();
    return tasks.where(SmartListMembership.isToday).length;
  }

  Future<int> getTomorrowTasksCount() async {
    final tasks = await _incompleteActiveTasks();
    return tasks.where(SmartListMembership.isTomorrow).length;
  }

  Future<int> getNext7DaysTasksCount() async {
    final tasks = await _incompleteActiveTasks();
    return tasks.where(SmartListMembership.isNextSevenDays).length;
  }

  Future<int> getAllIncompleteTasksCount() async =>
      getTasksCount(isDone: false);

  Future<int> getAllCompletedTasksCount() async => getTasksCount(isDone: true);

  Future<int> getTrashTasksCount() async =>
      collection.where().filter().deletedAtIsNotNull().count();

  /// 智能清单均只统计未删除、未完成的任务。
  Future<List<Task>> _incompleteActiveTasks() => collection
      .where()
      .filter()
      .deletedAtIsNull()
      .and()
      .completedAtIsNull()
      .findAll();
}
