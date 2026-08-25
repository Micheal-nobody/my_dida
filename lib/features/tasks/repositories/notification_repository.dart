import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_notification.dart';
import 'package:my_dida/features/tasks/models/task_notification_configuration.dart';

class NotificationRepository {
  NotificationRepository({Isar? isar}) : _isar = isar ?? getIt<Isar>();

  final Isar _isar;

  Future<Notification?> selectById(int id) => _isar.notifications.get(id);

  Future<List<TaskNotificationConfiguration>> configurationsForTask(
    int taskId,
  ) async {
    final links = await _isar.taskNotifications
        .where()
        .taskIdEqualTo(taskId)
        .findAll();
    final notifications = await _isar.notifications.getAll(
      links.map((item) => item.notificationId).toList(),
    );
    return notifications
        .whereType<Notification>()
        .map(TaskNotificationConfiguration.fromNotification)
        .toList();
  }

  Future<List<int>> allTaskNotificationIds() async {
    final links = await _isar.taskNotifications.where().findAll();
    return links.map((item) => item.notificationId).toSet().toList();
  }

  Future<List<TaskNotificationConfiguration>> replaceTaskConfigurations(
    int taskId,
    List<TaskNotificationConfiguration> requested,
  ) => _isar.writeTxn(() => _replaceTaskConfigurations(taskId, requested));

  Future<List<TaskNotificationConfiguration>> insertTaskWithConfigurations(
    Task task,
    List<TaskNotificationConfiguration> requested,
  ) => _isar.writeTxn(() async {
    task.time.validate();
    await _isar.tasks.put(task);
    return _replaceTaskConfigurations(task.id, requested);
  });

  Future<List<TaskNotificationConfiguration>> saveTaskWithConfigurations(
    Task task,
    List<TaskNotificationConfiguration> requested,
  ) => _isar.writeTxn(() async {
    task.time.validate();
    await _isar.tasks.put(task);
    return _replaceTaskConfigurations(task.id, requested);
  });

  Future<List<TaskNotificationConfiguration>> _replaceTaskConfigurations(
    int taskId,
    List<TaskNotificationConfiguration> requested,
  ) async {
    final links = await _isar.taskNotifications
        .where()
        .taskIdEqualTo(taskId)
        .findAll();
    final existingNotifications = (await _isar.notifications.getAll(
      links.map((item) => item.notificationId).toList(),
    )).whereType<Notification>().toList();
    final available = existingNotifications
        .map(TaskNotificationConfiguration.fromNotification)
        .toList();
    final saved = <TaskNotificationConfiguration>[];
    final retainedIds = <int>{};

    for (final draft in requested) {
      TaskNotificationConfiguration? match;
      if (draft.notificationId != null) {
        match = available
            .where((item) => item.notificationId == draft.notificationId)
            .firstOrNull;
      }
      match ??= available
          .where(
            (item) =>
                !retainedIds.contains(item.notificationId) &&
                item.sameSemantics(draft),
          )
          .firstOrNull;
      if (match != null) {
        retainedIds.add(match.notificationId!);
        saved.add(match);
        continue;
      }
      final notification = draft.toNotification()..validate();
      final id = await _isar.notifications.put(notification);
      if (id <= 0 || id > Notification.maxPlatformId) {
        await _isar.notifications.delete(id);
        throw StateError('通知 ID 超出 Android 32 位正整数范围：$id');
      }
      await _isar.taskNotifications.put(
        TaskNotification(taskId: taskId, notificationId: id),
      );
      retainedIds.add(id);
      saved.add(TaskNotificationConfiguration.fromNotification(notification));
    }

    final removedIds = existingNotifications
        .map((item) => item.id)
        .where((id) => !retainedIds.contains(id))
        .toList();
    final removedLinks = links
        .where((item) => removedIds.contains(item.notificationId))
        .map((item) => item.id)
        .toList();
    await _isar.taskNotifications.deleteAll(removedLinks);
    await _isar.notifications.deleteAll(removedIds);
    return saved;
  }

  Future<Notification> getOrCreatePomodoroNotification() async {
    final existing = await _isar.notifications
        .where()
        .kindEqualTo(NotificationKind.pomodoro)
        .findFirst();
    if (existing != null) return existing;
    return _isar.writeTxn(() async {
      final concurrent = await _isar.notifications
          .where()
          .kindEqualTo(NotificationKind.pomodoro)
          .findFirst();
      if (concurrent != null) return concurrent;
      final notification = Notification(kind: NotificationKind.pomodoro);
      await _isar.notifications.put(notification);
      notification.validate();
      return notification;
    });
  }

  Future<List<int>> deleteTaskConfigurations(int taskId) => _isar.writeTxn(
    () async {
      final links = await _isar.taskNotifications
          .where()
          .taskIdEqualTo(taskId)
          .findAll();
      final notificationIds = links.map((item) => item.notificationId).toList();
      await _isar.taskNotifications.deleteAll(
        links.map((item) => item.id).toList(),
      );
      await _isar.notifications.deleteAll(notificationIds);
      return notificationIds;
    },
  );
}
