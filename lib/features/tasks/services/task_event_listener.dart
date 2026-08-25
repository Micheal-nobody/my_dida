import 'dart:async';

import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/events/event_bus.dart';
import 'package:my_dida/features/checklist/events/checklist_events.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/pomodoro/events/pomodoro_events.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';
import 'package:my_dida/features/tasks/services/task_reminder_delivery_coordinator.dart';
import 'package:my_dida/features/tasks/services/task_reminder_service.dart';

class TaskEventListener {
  TaskEventListener({
    EventBus? eventBus,
    TaskRepository? taskRepository,
    TaskReminderService? taskReminderService,
    TaskReminderDeliveryCoordinator? reminderCoordinator,
    ChecklistRepository? checklistRepository,
  }) : _eventBus = eventBus ?? getIt<EventBus>(),
       _taskRepository = taskRepository ?? getIt<TaskRepository>(),
       _taskReminderService =
           taskReminderService ?? getIt<TaskReminderService>(),
       _reminderCoordinator = reminderCoordinator,
       _checklistRepository =
           checklistRepository ?? getIt<ChecklistRepository>() {
    _initSubscriptions();
  }

  final EventBus _eventBus;
  final TaskRepository _taskRepository;
  final TaskReminderService _taskReminderService;
  final TaskReminderDeliveryCoordinator? _reminderCoordinator;
  final ChecklistRepository _checklistRepository;
  final List<StreamSubscription> _subscriptions = [];

  Future<void> reconcileChecklistReferences() async {
    final checklists = await _checklistRepository.selectAll();
    await _taskRepository.repairInvalidChecklistReferences(
      checklists.map((checklist) => checklist.id).toSet(),
    );
  }

  void _initSubscriptions() {
    // 监听清单删除事件，将该清单下的任务移至 Inbox (ID = 1)
    _subscriptions
      ..add(
        _eventBus.on<ChecklistDeletedEvent>().listen((event) async {
          final affectedTasks = await _taskRepository.getTasksByChecklistId(
            event.checklistId,
          );
          for (final task in affectedTasks) {
            task.checklistId = 1;
          }
          await _taskRepository.insertAll(affectedTasks);
        }),
      )
      // 监听番茄钟自动完成任务事件
      ..add(
        _eventBus.on<PomodoroTaskCompletedEvent>().listen((event) async {
          final task = await _taskRepository.selectById(event.taskId);
          if (task != null) {
            await _taskRepository.updateTaskIsDone(task, true);
            task.isDone = true;
            final coordinator = _reminderCoordinator;
            if (coordinator == null) {
              await _taskReminderService.syncReminder(task);
            } else {
              await coordinator.syncTask(task);
            }
          }
        }),
      );
  }

  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
  }
}
