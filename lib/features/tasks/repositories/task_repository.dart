import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/utils/time_utils.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/shared/repositories/base_repository.dart';

class TaskRepository extends BaseRepository<Task> {
  TaskRepository() : _isar = getIt<Isar>();
  final Isar _isar;

  @override
  IsarCollection<Task> get collection => _isar.tasks;

  Future<List<Task>> getChildren(int parentTaskId) => collection
      .where()
      .parentTaskIdEqualTo(parentTaskId)
      .sortBySortOrder()
      .findAll();

  @override
  Future<Task?> selectById(int id) async {
    final task = await collection.get(id);
    if (task != null) {
      task.subTaskIds = (await getChildren(
        id,
      )).map((child) => child.id).toList();
    }
    return task;
  }

  @override
  Future<List<Task>> selectAll() async {
    final tasks = await collection.where().findAll();
    _hydrateChildren(tasks);
    return tasks;
  }

  // 添加数据
  Future<void> addData(Task data) async {
    await _isar.writeTxn(() async {
      await collection.put(data);
    });
  }

  // 获取所有数据
  Future<List<Task>> getAllData() async {
    final tasks = await collection.where().filter().deletedAtIsNull().findAll();
    _hydrateChildren(tasks);
    return tasks;
  }

  void _hydrateChildren(List<Task> tasks) {
    final byParent = <int, List<int>>{};
    for (final task in tasks) {
      final parentId = task.parentTaskId;
      if (parentId != null)
        byParent.putIfAbsent(parentId, () => []).add(task.id);
    }
    for (final task in tasks) task.subTaskIds = byParent[task.id] ?? const [];
  }

  Future<Task?> selectActiveById(int id) => collection
      .where()
      .filter()
      .idEqualTo(id)
      .and()
      .deletedAtIsNull()
      .findFirst();

  // 获取启用了通知提醒且未完成的任务
  Future<List<Task>> getActiveReminderTasks() async => collection
      .where()
      .filter()
      .deletedAtIsNull()
      .and()
      .completedAtIsNull()
      .and()
      .notificationEnabledEqualTo(true)
      .findAll();

  Future<List<Task>> getTodayTasks() async {
    final todayRange = DateTimeUtils.getTodayRange();

    return collection
        .where()
        .filter()
        .deletedAtIsNull()
        .and()
        .group(
          (q) => q.time(
            (t) => t
                .startTimeBetween(todayRange.start, todayRange.end)
                .or()
                .endTimeBetween(todayRange.start, todayRange.end),
          ),
        )
        .findAll();
  }

  // Optimized method to get tasks for a specific date range
  Future<List<Task>> getTasksForDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final dateRange = DateTimeUtils.getDateRange(startDate, endDate);

    final tasks = await collection.where().filter().deletedAtIsNull().findAll();
    return tasks.where((task) {
      final start = task.time.startTime;
      final end = task.time.endTime;
      if (start == null && end == null) return true;
      final effectiveStart = start ?? end!;
      final effectiveEnd = end ?? start!;
      return !effectiveEnd.isBefore(dateRange.start) &&
          !effectiveStart.isAfter(dateRange.end);
    }).toList();
  }

  // Get tasks for multiple specific dates (more efficient than individual queries)
  Future<List<Task>> getTasksForDates(List<DateTime> dates) async {
    if (dates.isEmpty) return [];

    final startDate = dates.reduce((a, b) => a.isBefore(b) ? a : b);
    final endDate = dates.reduce((a, b) => a.isAfter(b) ? a : b);

    return getTasksForDateRange(startDate, endDate);
  }

  // Get only incomplete tasks for better performance when completed tasks aren't needed
  Future<List<Task>> getIncompleteTasksForDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    return (await getTasksForDateRange(
      startDate,
      endDate,
    )).where((task) => !task.isDone).toList();
  }

  Future<void> addTask(Task newTask) async {
    await _isar.writeTxn(() async {
      await collection.put(newTask);
    });
  }

  Future<List<Task>> getTasksByChecklistId(int id) async => collection
      .where()
      .filter()
      .checklistIdEqualTo(id)
      .and()
      .deletedAtIsNull()
      .findAll();

  Future<void> updateTaskIsDone(Task task, bool value) async {
    await _isar.writeTxn(() async {
      task.isDone = value;
      await collection.put(task);
    });
  }

  Future<List<Task>> getTasksForDate(DateTime date) async {
    final dateRange = DateTimeUtils.getDateRange(date, date);

    return collection
        .where()
        .filter()
        .deletedAtIsNull()
        .and()
        .group(
          (q) => q.time(
            (t) => t
                .startTimeBetween(dateRange.start, dateRange.end)
                .or()
                .endTimeBetween(dateRange.start, dateRange.end),
          ),
        )
        .findAll();
  }

  Stream<List<Task>> watchByChecklistId(int id) => collection
      .where()
      .filter()
      .checklistIdEqualTo(id)
      .and()
      .deletedAtIsNull()
      .watch(fireImmediately: true);

  Stream<List<Task>> watchTodayTasks() {
    final todayRange = DateTimeUtils.getTodayRange();
    return collection
        .where()
        .filter()
        .deletedAtIsNull()
        .and()
        .group(
          (q) => q.time(
            (t) => t
                .startTimeBetween(todayRange.start, todayRange.end)
                .or()
                .endTimeBetween(todayRange.start, todayRange.end),
          ),
        )
        .watch(fireImmediately: true);
  }

  Stream<List<Task>> watchTomorrowTasks() {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final tomorrowRange = DateTimeUtils.getDateRange(tomorrow, tomorrow);
    return collection
        .where()
        .filter()
        .deletedAtIsNull()
        .and()
        .completedAtIsNull()
        .and()
        .group(
          (q) => q.time(
            (t) => t
                .startTimeBetween(tomorrowRange.start, tomorrowRange.end)
                .or()
                .endTimeBetween(tomorrowRange.start, tomorrowRange.end),
          ),
        )
        .watch(fireImmediately: true);
  }

  Stream<List<Task>> watchNext7DaysTasks() {
    final now = DateTime.now();
    final end = now.add(const Duration(days: 6));
    final range = DateTimeUtils.getDateRange(now, end);
    return collection
        .where()
        .filter()
        .deletedAtIsNull()
        .and()
        .completedAtIsNull()
        .and()
        .group(
          (q) => q.time(
            (t) => t
                .startTimeBetween(range.start, range.end)
                .or()
                .endTimeBetween(range.start, range.end),
          ),
        )
        .watch(fireImmediately: true);
  }

  Stream<List<Task>> watchAllIncompleteTasks() => collection
      .where()
      .filter()
      .deletedAtIsNull()
      .and()
      .completedAtIsNull()
      .watch(fireImmediately: true);

  Stream<List<Task>> watchAllCompletedTasks() => collection
      .where()
      .filter()
      .deletedAtIsNull()
      .and()
      .completedAtIsNotNull()
      .watch(fireImmediately: true);

  Stream<List<Task>> watchTrashTasks() => collection
      .where()
      .filter()
      .deletedAtIsNotNull()
      .sortByDeletedAtDesc()
      .watch(fireImmediately: true);

  Stream<List<Task>> watchAllTasks() => collection
      .where()
      .filter()
      .deletedAtIsNull()
      .watch(fireImmediately: true);

  Future<int> getTasksCount({
    DateTime? start,
    DateTime? end,
    bool? isDone,
    int? checklistId,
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
    if (start != null && end != null) {
      query = query.group(
        (q) => q.time(
          (t) => t.startTimeBetween(start, end).or().endTimeBetween(start, end),
        ),
      );
    }
    return query.count();
  }

  Future<int> getTodayTasksCount() async {
    final todayRange = DateTimeUtils.getTodayRange();
    return getTasksCount(
      start: todayRange.start,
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
    );
  }

  Future<int> getNext7DaysTasksCount() async {
    final now = DateTime.now();
    final end = now.add(const Duration(days: 6));
    final range = DateTimeUtils.getDateRange(now, end);
    return getTasksCount(start: range.start, end: range.end, isDone: false);
  }

  Future<int> getInboxTasksCount() async =>
      getTasksCount(checklistId: 1, isDone: false);

  Future<int> getAllIncompleteTasksCount() async =>
      getTasksCount(isDone: false);

  Future<int> getAllCompletedTasksCount() async => getTasksCount(isDone: true);

  Future<int> getTrashTasksCount() async =>
      collection.where().filter().deletedAtIsNotNull().count();

  Future<List<Task>> softDeleteTree(int rootTaskId, DateTime deletedAt) async {
    final affected = <Task>[];
    await _isar.writeTxn(() async {
      Future<void> mark(int taskId) async {
        final task = await collection.get(taskId);
        if (task == null || task.deletedAt != null) {
          return;
        }
        task.deletedAt = deletedAt;
        affected.add(task);
        final children = await collection
            .where()
            .parentTaskIdEqualTo(task.id)
            .findAll();
        for (final child in children) {
          await mark(child.id);
        }
      }

      await mark(rootTaskId);
      if (affected.isNotEmpty) {
        await collection.putAll(affected);
      }
    });
    return affected;
  }

  Future<List<Task>> restoreTree(
    int rootTaskId, {
    required Future<bool> Function(int checklistId) checklistExists,
  }) async {
    final root = await collection.get(rootTaskId);
    final deletionMarker = root?.deletedAt;
    if (root == null || deletionMarker == null) {
      return const [];
    }

    final affected = <Task>[];
    await _isar.writeTxn(() async {
      Future<void> restore(int taskId) async {
        final task = await collection.get(taskId);
        if (task == null || task.deletedAt != deletionMarker) {
          return;
        }
        task.deletedAt = null;
        final checklistId = task.checklistId;
        if (checklistId == null || !await checklistExists(checklistId)) {
          task.checklistId = 1;
        }
        affected.add(task);
        final children = await collection
            .where()
            .parentTaskIdEqualTo(task.id)
            .findAll();
        for (final child in children) {
          await restore(child.id);
        }
      }

      await restore(rootTaskId);
      if (affected.isNotEmpty) {
        await collection.putAll(affected);
      }
    });
    return affected;
  }

  Future<List<Task>> deleteTreePermanently(int rootTaskId) async {
    final removed = <Task>[];
    await _isar.writeTxn(() async {
      Future<void> collect(int taskId) async {
        final task = await collection.get(taskId);
        if (task == null) {
          return;
        }
        removed.add(task);
        final children = await collection
            .where()
            .parentTaskIdEqualTo(task.id)
            .findAll();
        for (final child in children) {
          await collect(child.id);
        }
      }

      await collect(rootTaskId);
      if (removed.isEmpty) {
        return;
      }
      await collection.deleteAll(removed.map((task) => task.id).toList());
    });
    return removed;
  }

  Future<List<Task>> emptyTrash() async {
    final trashed = await collection
        .where()
        .filter()
        .deletedAtIsNotNull()
        .findAll();
    await _isar.writeTxn(() async {
      await collection.deleteAll(trashed.map((task) => task.id).toList());
    });
    return trashed;
  }

  Future<void> repairInvalidChecklistReferences(
    Set<int> validChecklistIds,
  ) async {
    final tasks = await collection.where().filter().deletedAtIsNull().findAll();
    final invalid = tasks
        .where(
          (task) =>
              task.checklistId == null ||
              !validChecklistIds.contains(task.checklistId),
        )
        .toList();
    if (invalid.isEmpty) {
      return;
    }
    for (final task in invalid) {
      task.checklistId = 1;
    }
    await _isar.writeTxn(() async => collection.putAll(invalid));
  }
}
