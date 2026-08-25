import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/repositories/notification_repository.dart';
import 'package:my_dida/features/tasks/services/attachment_service.dart';
import 'package:my_dida/features/tasks/services/task_mutation_support.dart';
import 'package:my_dida/features/tasks/services/task_reminder_delivery_coordinator.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';

class TaskTrashService extends TaskMutationSupport {
  TaskTrashService(
    super.taskRepository, {
    required this.reminderService,
    required this.attachmentService,
    required this.checklistExists,
    this.reminderCoordinator,
  });

  final TaskReminderService reminderService;
  final TaskReminderDeliveryCoordinator? reminderCoordinator;
  final AttachmentService attachmentService;
  final Future<bool> Function(int checklistId) checklistExists;

  Future<TaskMutationResult> moveToTrash(int taskId) async {
    final affected = await taskRepository.softDeleteTree(
      taskId,
      DateTime.now(),
    );
    final warnings = <TaskMutationWarning>[];
    for (final task in affected) {
      try {
        await _cancelTask(task.id);
      } catch (error) {
        warnings.add(_warning(task, '提醒取消失败：$error'));
      }
    }
    return _result(taskId, affected, warnings);
  }

  Future<TaskMutationResult> restore(int taskId) async {
    final affected = await taskRepository.restoreTree(
      taskId,
      checklistExists: checklistExists,
    );
    final warnings = <TaskMutationWarning>[];
    for (final task in affected) {
      try {
        await _syncTask(task);
      } catch (error) {
        warnings.add(_warning(task, '提醒恢复失败：$error'));
      }
    }
    return _result(taskId, affected, warnings);
  }

  Future<TaskMutationResult> deletePermanently(int taskId) async {
    final affected = await taskRepository.deleteTreePermanently(taskId);
    return _result(taskId, affected, await _cleanup(affected));
  }

  Future<TaskMutationResult> emptyTrash() async {
    final affected = await taskRepository.emptyTrash();
    return _result(null, affected, await _cleanup(affected));
  }

  Future<List<TaskMutationWarning>> _cleanup(List<Task> tasks) async {
    final warnings = <TaskMutationWarning>[];
    for (final task in tasks) {
      final notificationIds = await getIt<NotificationRepository>()
          .deleteTaskConfigurations(task.id);
      for (final notificationId in notificationIds) {
        try {
          final coordinator = reminderCoordinator;
          if (coordinator == null) {
            await reminderService.cancelNotification(notificationId);
          } else {
            await coordinator.cancelNotification(notificationId);
          }
        } catch (error) {
          warnings.add(_warning(task, '提醒取消失败：$error'));
        }
      }
      try {
        await attachmentService.deleteAllAttachments(task.id);
      } catch (error) {
        warnings.add(
          TaskMutationWarning(
            type: TaskMutationWarningType.attachmentCleanup,
            message: '任务“${task.name}”的附件清理失败：$error',
          ),
        );
      }
    }
    return warnings;
  }

  TaskMutationWarning _warning(Task task, String message) =>
      TaskMutationWarning(
        type: TaskMutationWarningType.reminderSync,
        message: '任务“${task.name}”的$message',
      );

  Future<void> _syncTask(Task task) {
    final coordinator = reminderCoordinator;
    return coordinator == null
        ? reminderService.syncReminder(task)
        : coordinator.syncTask(task);
  }

  Future<void> _cancelTask(int taskId) {
    final coordinator = reminderCoordinator;
    return coordinator == null
        ? reminderService.cancelReminder(taskId)
        : coordinator.cancelTask(taskId);
  }

  TaskMutationResult _result(
    int? primaryTaskId,
    List<Task> tasks,
    List<TaskMutationWarning> warnings,
  ) => TaskMutationResult(
    primaryTaskId: primaryTaskId,
    revisions: {for (final task in tasks) task.id: task.revision},
    warnings: warnings,
  );
}
