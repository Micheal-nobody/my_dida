import 'dart:async';

import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/logger/logger.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_notification_configuration.dart';
import 'package:my_dida/features/tasks/models/task_reminder_plan.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';

class TaskReminderTrigger {
  const TaskReminderTrigger({required this.task, required this.plan});

  final Task task;
  final TaskReminderPlan plan;
}

class ActiveReminderManager {
  ActiveReminderManager({
    TaskRepository? taskRepository,
    NotificationRepository? notificationRepository,
    TaskReminderService? taskReminderService,
  }) : _taskRepository = taskRepository ?? getIt<TaskRepository>(),
       _notificationRepository =
           notificationRepository ?? getIt<NotificationRepository>(),
       _taskReminderService =
           taskReminderService ?? getIt<TaskReminderService>();

  final TaskRepository _taskRepository;
  final NotificationRepository _notificationRepository;
  final TaskReminderService _taskReminderService;
  final StreamController<TaskReminderTrigger> _activeTriggerController =
      StreamController<TaskReminderTrigger>.broadcast();

  Stream<TaskReminderTrigger> get reminderTriggers =>
      _activeTriggerController.stream;

  Stream<Task> get activeTriggers =>
      _activeTriggerController.stream.map((trigger) => trigger.task);

  Timer? _checkTimer;
  final Set<String> _remindedKeys = {};
  Future<void> _transition = Future.value();
  bool _foreground = false;
  bool _checking = false;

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
    _startTimer(checkInterval);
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
  }

  void startForegroundCheck({
    Duration checkInterval = const Duration(minutes: 1),
  }) {
    unawaited(enterForeground(checkInterval: checkInterval));
  }

  void _startTimer(Duration checkInterval) {
    _checkTimer?.cancel();
    if (checkInterval == const Duration(minutes: 1)) {
      final now = DateTime.now();
      final nextMinute = DateTime(
        now.year,
        now.month,
        now.day,
        now.hour,
        now.minute + 1,
      );
      _checkTimer = Timer(nextMinute.difference(now), () {
        unawaited(_checkReminders());
        _checkTimer = Timer.periodic(
          checkInterval,
          (_) => unawaited(_checkReminders()),
        );
      });
    } else {
      _checkTimer = Timer.periodic(
        checkInterval,
        (_) => unawaited(_checkReminders()),
      );
    }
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
    }
  }

  String _key(TaskReminderPlan plan) =>
      '${plan.notificationId}_${plan.triggerAt.toIso8601String()}';

  void dispose() {
    stopForegroundCheck();
    _activeTriggerController.close();
  }
}
