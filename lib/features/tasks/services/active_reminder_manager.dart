import 'dart:async';

import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/logger/logger.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_notification_configuration.dart';
import 'package:my_dida/features/tasks/models/task_reminder_plan.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_reminder_delivery_coordinator.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';

class TaskReminderTrigger {
  const TaskReminderTrigger({required this.task, required this.plan});

  final Task task;
  final TaskReminderPlan plan;
}

class ActiveReminderManager implements TaskReminderDeliveryCoordinator {
  ActiveReminderManager({
    TaskRepository? taskRepository,
    NotificationRepository? notificationRepository,
    TaskReminderService? taskReminderService,
    this.retryDelay = const Duration(seconds: 30),
  }) : _taskRepository = taskRepository ?? getIt<TaskRepository>(),
       _notificationRepository =
           notificationRepository ?? getIt<NotificationRepository>(),
       _taskReminderService =
           taskReminderService ?? getIt<TaskReminderService>();

  final TaskRepository _taskRepository;
  final NotificationRepository _notificationRepository;
  final TaskReminderService _taskReminderService;
  final Duration retryDelay;
  final StreamController<TaskReminderTrigger> _activeTriggerController =
      StreamController<TaskReminderTrigger>.broadcast();

  Stream<TaskReminderTrigger> get reminderTriggers =>
      _activeTriggerController.stream;

  Stream<Task> get activeTriggers =>
      _activeTriggerController.stream.map((trigger) => trigger.task);

  Timer? _checkTimer;
  Timer? _retryTimer;
  final Set<String> _remindedKeys = {};
  final Set<int> _pendingSyncTaskIds = {};
  Future<void> _transition = Future.value();
  bool _foreground = false;
  bool _checking = false;

  @override
  Future<void> syncTask(Task task) => _serialize(() async {
    try {
      if (_foreground) {
        await _taskReminderService.cancelReminder(task.id);
        await _refreshForegroundTimer();
      } else {
        await _taskReminderService.syncReminder(task);
      }
      _pendingSyncTaskIds.remove(task.id);
    } catch (_) {
      _pendingSyncTaskIds.add(task.id);
      _scheduleRetry();
      rethrow;
    }
  });

  @override
  Future<void> cancelTask(int taskId) => _serialize(() async {
    _pendingSyncTaskIds.remove(taskId);
    await _taskReminderService.cancelReminder(taskId);
    if (_foreground) await _refreshForegroundTimer();
  });

  @override
  Future<void> cancelNotification(int notificationId) =>
      _taskReminderService.cancelNotification(notificationId);

  Future<void> reconcileScheduledReminders() async {
    if (_foreground) {
      await _taskReminderService.reconcile(const []);
      return;
    }
    final tasks = await _taskRepository.getActiveReminderTasks();
    await _taskReminderService.reconcile(tasks);
  }

  Future<void> enterForeground({
    Duration checkInterval = const Duration(minutes: 1),
  }) => _serialize(() async {
    if (_foreground) return;
    _foreground = true;
    await _taskReminderService.reconcile(const []);
    await _markPastRemindersAsReminded(DateTime.now());
    await _refreshForegroundTimer(maxDelay: checkInterval);
  });

  Future<void> enterBackground() => _serialize(() async {
    if (!_foreground) return;
    _foreground = false;
    stopForegroundCheck();
    await reconcileScheduledReminders();
  });

  Future<void> _serialize(Future<void> Function() operation) {
    final result = _transition.then((_) => operation());
    _transition = result.catchError((Object error, StackTrace stackTrace) {
      logger.e('任务提醒生命周期切换失败: $error');
    });
    return result;
  }

  Future<void> snooze(int taskId, Duration duration) async {
    final existing = await _notificationRepository.configurationsForTask(
      taskId,
    );
    await _notificationRepository.replaceTaskConfigurations(taskId, [
      ...existing.where((item) => item.kind != NotificationKind.snoozedTask),
      TaskNotificationConfiguration.snoozed(
        triggerAt: DateTime.now().add(duration).toUtc(),
      ),
    ]);
    final task = await _taskRepository.selectById(taskId);
    if (task == null) throw StateError('任务不存在：$taskId');
    await syncTask(task);
  }

  void startForegroundCheck({
    Duration checkInterval = const Duration(minutes: 1),
  }) {
    unawaited(enterForeground(checkInterval: checkInterval));
  }

  void _startTimer(Duration delay) {
    _checkTimer?.cancel();
    _checkTimer = Timer(delay, () => unawaited(_checkReminders()));
  }

  void stopForegroundCheck() {
    _checkTimer?.cancel();
    _checkTimer = null;
  }

  Future<void> _markPastRemindersAsReminded(DateTime now) async {
    _remindedKeys.clear();
    final tasks = await _taskRepository.getActiveReminderTasks();
    for (final task in tasks) {
      for (final plan in await _taskReminderService.plansForTask(
        task,
        now: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      )) {
        if (plan.triggerAt.isBefore(now.toUtc())) {
          _remindedKeys.add(_key(plan));
        }
      }
    }
  }

  Future<void> _checkReminders() async {
    if (_checking || !_foreground) return;
    _checking = true;
    try {
      final tasks = await _taskRepository.getActiveReminderTasks();
      final now = DateTime.now().toUtc();
      for (final task in tasks) {
        final configurations = await _notificationRepository
            .configurationsForTask(task.id);
        for (final plan in await _taskReminderService.plansForTask(
          task,
          now: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
          configurations: configurations,
        )) {
          final key = _key(plan);
          if (!plan.triggerAt.isAfter(now) && _remindedKeys.add(key)) {
            _activeTriggerController.add(
              TaskReminderTrigger(task: task, plan: plan),
            );
            final matched = configurations.where(
              (item) => item.notificationId == plan.notificationId,
            );
            if (matched.isNotEmpty &&
                matched.single.kind == NotificationKind.snoozedTask) {
              await _notificationRepository.replaceTaskConfigurations(
                task.id,
                configurations
                    .where((item) => item.notificationId != plan.notificationId)
                    .toList(),
              );
            }
          }
        }
      }
    } on Exception catch (error) {
      logger.w('前台任务提醒检查失败: $error');
    } finally {
      _checking = false;
      if (_foreground) await _refreshForegroundTimer();
    }
  }

  Future<void> _refreshForegroundTimer({Duration? maxDelay}) async {
    if (!_foreground) return;
    _checkTimer?.cancel();
    final now = DateTime.now().toUtc();
    DateTime? nearest;
    final tasks = await _taskRepository.getActiveReminderTasks();
    for (final task in tasks) {
      final configurations = await _notificationRepository
          .configurationsForTask(task.id);
      for (final plan in await _taskReminderService.plansForTask(
        task,
        now: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        configurations: configurations,
      )) {
        if (_remindedKeys.contains(_key(plan))) continue;
        if (!plan.triggerAt.isAfter(now)) {
          nearest = now;
          break;
        }
        if (nearest == null || plan.triggerAt.isBefore(nearest)) {
          nearest = plan.triggerAt;
        }
      }
      if (nearest == now) break;
    }
    if (nearest == null && maxDelay == null) return;
    var delay = nearest?.difference(now) ?? maxDelay!;
    if (maxDelay != null && delay > maxDelay) delay = maxDelay;
    if (delay.isNegative) delay = Duration.zero;
    _startTimer(delay);
  }

  void _scheduleRetry() {
    if (_retryTimer?.isActive ?? false) return;
    _retryTimer = Timer(retryDelay, () async {
      final ids = _pendingSyncTaskIds.toList();
      for (final id in ids) {
        final task = await _taskRepository.selectById(id);
        if (task == null) {
          _pendingSyncTaskIds.remove(id);
          continue;
        }
        try {
          if (_foreground) {
            await _taskReminderService.cancelReminder(id);
          } else {
            await _taskReminderService.syncReminder(task);
          }
          _pendingSyncTaskIds.remove(id);
        } on Object catch (error) {
          logger.w('任务提醒重试失败: $error');
        }
      }
      if (_foreground) await _refreshForegroundTimer();
      if (_pendingSyncTaskIds.isNotEmpty) _scheduleRetry();
    });
  }

  String _key(TaskReminderPlan plan) =>
      '${plan.notificationId}_${plan.triggerAt.toIso8601String()}';

  void dispose() {
    stopForegroundCheck();
    _retryTimer?.cancel();
    _activeTriggerController.close();
  }
}
