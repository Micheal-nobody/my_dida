import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/core/events/event_bus.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/checklist/events/checklist_events.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/tasks/repositories/task_repository.dart';

abstract class ChecklistLifecycleManager {
  Future<Checklist> createChecklist(String name, int colorValue);

  Future<void> updateChecklist(Checklist checklist);

  Future<void> deleteChecklist(int id, {required String name});
}

class ChecklistLifecycleManagerImpl implements ChecklistLifecycleManager {
  ChecklistLifecycleManagerImpl({
    ChecklistRepository? checklistRepository,
    TaskRepository? taskRepository,
    AppMessageService? messageService,
    EventBus? eventBus,
  }) : _checklistRepository =
           checklistRepository ?? getIt<ChecklistRepository>(),
       _taskRepository = taskRepository ?? getIt<TaskRepository>(),
       _messageService = messageService ?? getIt<AppMessageService>(),
       _eventBus = eventBus ?? getIt<EventBus>();

  final ChecklistRepository _checklistRepository;
  final TaskRepository _taskRepository;
  final AppMessageService _messageService;
  final EventBus _eventBus;

  @override
  Future<Checklist> createChecklist(String name, int colorValue) async {
    try {
      if (name.trim().isEmpty) {
        throw const ChecklistException('清单名称不能为空');
      }
      final checklist = Checklist(name: name, colorValue: colorValue);
      final id = await _checklistRepository.insert(checklist);

      checklist.id = id;

      _messageService.showSuccess('清单创建成功！');
      return checklist;
    } catch (e) {
      _messageService.showError('创建清单失败: $e');
      throw ChecklistException('Failed to create checklist: $e');
    }
  }

  @override
  Future<void> updateChecklist(Checklist checklist) async {
    try {
      if (checklist.name.trim().isEmpty) {
        throw const ChecklistException('清单名称不能为空');
      }

      await _checklistRepository.update(checklist);

      _messageService.showSuccess('清单更新成功！');
    } catch (e) {
      _messageService.showError('更新清单失败: $e');
      throw ChecklistException('Failed to update checklist: $e');
    }
  }

  @override
  Future<void> deleteChecklist(int id, {required String name}) async {
    try {
      final checklist = await _checklistRepository.selectById(id);
      if (checklist == null) {
        throw const ChecklistException('清单不存在');
      }

      final affectedTasks = await _taskRepository.getTasksByChecklistId(id);
      final affectedTaskIds = affectedTasks.map((t) => t.id).toList();

      // 触发领域事件，让任务模块自行重置任务的清单 ID
      _eventBus.fire(
        ChecklistDeletedEvent(
          checklistId: id,
          affectedTaskIds: affectedTaskIds,
        ),
      );

      // Delete the checklist itself
      await _checklistRepository.deleteById(id);

      _messageService.showSuccess('Deleted "$name"');
    } catch (e) {
      _messageService.showError('Error deleting: $e');
      throw ChecklistException('Failed to delete checklist: $e');
    }
  }
}
