import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/core/events/event_bus.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/checklist/events/checklist_events.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/checklist/services/checklist_organization_manager.dart';

class ChecklistLifecycleManager {
  ChecklistLifecycleManager({
    ChecklistRepository? checklistRepository,
    AppMessageService? messageService,
    EventBus? eventBus,
  }) : _checklistRepository =
           checklistRepository ?? getIt<ChecklistRepository>(),
       _messageService = messageService ?? getIt<AppMessageService>(),
       _eventBus = eventBus ?? getIt<EventBus>();

  final ChecklistRepository _checklistRepository;
  final AppMessageService _messageService;
  final EventBus _eventBus;

  static const reservedNames = {'inbox', '收集箱'};

  Future<Checklist> createChecklist(String name, int colorValue) async {
    try {
      if (name.trim().isEmpty) {
        throw const ChecklistException('清单名称不能为空');
      }
      if (reservedNames.contains(name.trim().toLowerCase()) ||
          await _checklistRepository.nameExists(name)) {
        throw const ChecklistException('清单名称已存在或属于收集箱保留名称');
      }
      final rootChecklists = (await _checklistRepository.getAllData())
          .where(
            (item) => item.folderId == null && item.role != ChecklistRole.inbox,
          )
          .toList();
      final checklist = Checklist(
        name: name,
        colorValue: colorValue,
        sortOrder: rootChecklists.isEmpty
            ? 0
            : rootChecklists
                      .map((item) => item.sortOrder)
                      .reduce((a, b) => a > b ? a : b) +
                  ChecklistOrganizationManager.orderGap,
      );
      final id = await _checklistRepository.insert(checklist);

      checklist.id = id;

      _messageService.showSuccess('清单创建成功！');
      return checklist;
    } catch (e) {
      _messageService.showError('创建清单失败: $e');
      throw ChecklistException('Failed to create checklist: $e');
    }
  }

  Future<void> updateChecklist(Checklist checklist) async {
    try {
      if (checklist.name.trim().isEmpty) {
        throw const ChecklistException('清单名称不能为空');
      }
      if (checklist.role == ChecklistRole.inbox) {
        final original = await _checklistRepository.selectById(checklist.id);
        if (original != null &&
            (original.name != checklist.name || checklist.folderId != null)) {
          throw const ChecklistException('收集箱不能重命名或移入文件夹');
        }
      } else if (reservedNames.contains(checklist.name.trim().toLowerCase()) ||
          await _checklistRepository.nameExists(
            checklist.name,
            excludingId: checklist.id,
          )) {
        throw const ChecklistException('清单名称已存在或属于收集箱保留名称');
      }

      await _checklistRepository.update(checklist);

      _messageService.showSuccess('清单更新成功！');
    } catch (e) {
      _messageService.showError('更新清单失败: $e');
      throw ChecklistException('Failed to update checklist: $e');
    }
  }

  Future<void> deleteChecklist(int id, {required String name}) async {
    try {
      final checklist = await _checklistRepository.selectById(id);
      if (checklist == null) {
        throw const ChecklistException('清单不存在');
      }
      if (checklist.role == ChecklistRole.inbox) {
        throw const ChecklistException('收集箱不能删除');
      }

      // 触发领域事件，让任务模块自行重置任务的清单 ID
      _eventBus.fire(ChecklistDeletedEvent(checklistId: id));

      // Delete the checklist itself
      await _checklistRepository.deleteById(id);

      _messageService.showSuccess('Deleted "$name"');
    } catch (e) {
      _messageService.showError('Error deleting: $e');
      throw ChecklistException('Failed to delete checklist: $e');
    }
  }
}
