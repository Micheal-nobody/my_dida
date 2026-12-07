import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/utils/time_utils.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_notification.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_repository/task_query_mixin.dart';
import 'package:my_dida/features/tasks/repositories/task_repository/task_smartTasks_query.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';
import 'package:my_dida/shared/repositories/base_repository.dart';

class TaskRepository extends BaseRepository<Task>
    with TaskQueryMixin, TaskSmartTasksQuery {
  final TaskScheduleDomain _scheduleDomain = TaskScheduleDomain();

  @override
  Future<Task?> selectById(Id id) async {
    final task = await collection.get(id);
    if (task != null && getIt.isRegistered<NotificationRepository>()) {
      task.initialNotifications = await getIt<NotificationRepository>()
          .configurationsForTask(task.id);
    }
    return task;
  }

  @override
  Future<List<Task>> selectAll() async {
    final tasks = await collection.where().findAll();
    if (!getIt.isRegistered<NotificationRepository>()) return tasks;
    for (final task in tasks) {
      task.initialNotifications = await getIt<NotificationRepository>()
          .configurationsForTask(task.id);
    }
    return tasks;
  }

  @override
  IsarCollection<Task> get collection => isar.tasks;

  Future<List<Task>> selectByParentId(int parentId) => collection
      .where()
      .filter()
      .parentTaskIdEqualTo(parentId)
      .and()
      .deletedAtIsNull()
      .findAll();

  Future<Task?> selectActiveById(int id) => collection
      .where()
      .filter()
      .idEqualTo(id)
      .and()
      .deletedAtIsNull()
      .findFirst();

  // 获取启用了通知提醒且未完成的任务
  Future<List<Task>> getActiveReminderTasks() async {
    final taskIds = (await isar.taskNotifications.where().findAll())
        .map((item) => item.taskId)
        .toSet();
    if (taskIds.isEmpty) return const [];
    return (await collection.getAll(taskIds.toList()))
        .whereType<Task>()
        .where((task) => task.deletedAt == null && task.completedAt == null)
        .toList();
  }

  Future<List<Task>> getTodayTasks() async {
    final todayRange = DateTimeUtils.getTodayRange();
    return (await getAllData())
        .where((task) => _overlaps(task, todayRange.start, todayRange.end))
        .toList();
  }

  // Optimized method to get tasks for a specific date range
  Future<List<Task>> selectTasksByDateRange(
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

    return selectTasksByDateRange(startDate, endDate);
  }

  // Get only incomplete tasks for better performance when completed tasks aren't needed
  Future<List<Task>> getIncompleteTasksForDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    return (await selectTasksByDateRange(
      startDate,
      endDate,
    )).where((task) => !task.isDone).toList();
  }

  Future<void> addTask(Task newTask) async {
    newTask.time.validate();
    await isar.writeTxn(() async {
      await collection.put(newTask);
    });
  }

  @override
  Future<void> update(Task entity) async {
    entity.time.validate();
    await isar.writeTxn(() async => collection.put(entity));
  }

  Future<List<Task>> getTasksByChecklistId(int id) async => collection
      .where()
      .filter()
      .checklistIdEqualTo(id)
      .and()
      .deletedAtIsNull()
      .findAll();

  Future<void> updateTaskIsDone(Task task, bool value) async {
    await isar.writeTxn(() async {
      task.isDone = value;
      await collection.put(task);
    });
  }

  Future<List<Task>> getTasksForDate(DateTime date) async {
    final dateRange = DateTimeUtils.getDateRange(date, date);
    return (await getAllData())
        .where((task) => _overlaps(task, dateRange.start, dateRange.end))
        .toList();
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
    final today = DateTimeUtils.startOfDay(DateTime.now());
    return watchAllTasks().map(
      (tasks) => tasks.where((task) {
        if (_overlaps(task, todayRange.start, todayRange.end)) return true;
        if (task.isDone) return false;
        final anchor = task.scheduleAnchor;
        return anchor != null &&
            DateTime(anchor.year, anchor.month, anchor.day).isBefore(today);
      }).toList(),
    );
  }

  Stream<List<Task>> watchTomorrowTasks() {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final tomorrowRange = DateTimeUtils.getDateRange(tomorrow, tomorrow);
    return watchAllIncompleteTasks().map(
      (tasks) => tasks
          .where(
            (task) =>
                _anchorOnOrAfterToday(task) &&
                _overlaps(task, tomorrowRange.start, tomorrowRange.end),
          )
          .toList(),
    );
  }

  Stream<List<Task>> watchNext7DaysTasks() {
    final now = DateTime.now();
    final end = now.add(const Duration(days: 6));
    final range = DateTimeUtils.getDateRange(now, end);
    return watchAllIncompleteTasks().map(
      (tasks) => tasks
          .where(
            (task) =>
                _anchorOnOrAfterToday(task) &&
                _overlaps(task, range.start, range.end),
          )
          .toList(),
    );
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

  Stream<List<List<String>>> watchAllTags() => collection
      .filter()
      .tagsIsNotEmpty()
      .tagsProperty()
      .watch(fireImmediately: true);

  Future<List<Task>> softDeleteTree(int rootTaskId, DateTime deletedAt) async {
    final affected = <Task>[];
    await isar.writeTxn(() async {
      Future<void> mark(int taskId) async {
        final task = await collection.get(taskId);
        if (task == null || task.deletedAt != null) {
          return;
        }
        task
          ..deletedAt = deletedAt
          ..revision = task.revision + 1;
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
    await isar.writeTxn(() async {
      Future<void> restore(int taskId) async {
        final task = await collection.get(taskId);
        if (task == null || task.deletedAt != deletionMarker) {
          return;
        }
        task
          ..deletedAt = null
          ..revision = task.revision + 1;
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
    await isar.writeTxn(() async {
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
    await isar.writeTxn(() async {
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
    await isar.writeTxn(() async => collection.putAll(invalid));
  }

  bool _anchorOnOrAfterToday(Task task) {
    final anchor = task.scheduleAnchor;
    if (anchor == null) return false;
    final today = DateTimeUtils.startOfDay(DateTime.now());
    return !DateTime(anchor.year, anchor.month, anchor.day).isBefore(today);
  }

  bool _overlaps(Task task, DateTime start, DateTime end) {
    return _scheduleDomain.overlapsDateRange(
      TaskSchedule.fromTask(task),
      start,
      end,
    );
  }
}
