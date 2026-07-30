import 'package:flutter/cupertino.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/logger/logger.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/checklist/services/checklist_lifecycle_manager.dart';
import 'package:my_dida/features/checklist/services/checklist_organization_manager.dart';

///1、记录todoList页面当前所属收藏夹
class ChecklistProvider extends ChangeNotifier {
  ChecklistProvider({
    ChecklistRepository? checklistRepository,
    ChecklistLifecycleManager? checklistLifecycleManager,
    ChecklistOrganizationManager? organizationManager,
  }) : _checkListRepository =
           checklistRepository ?? getIt<ChecklistRepository>(),
       _checklistLifecycleManager =
           checklistLifecycleManager ?? getIt<ChecklistLifecycleManager>(),
       _organizationManager =
           organizationManager ?? getIt<ChecklistOrganizationManager>(),
       _currentCheckList = AppConstants.todayCheckList {
    loadAllChecklistes();
  }

  List<ChecklistVO> allCheckLists = [];
  List<Checklist> physicalChecklists = [];
  List<ChecklistFolder> folders = [];

  ChecklistVO get currentCheckList => _currentCheckList;

  /// 注入 Repository，设置默认收藏夹为 “今天”
  ChecklistVO _currentCheckList;
  final ChecklistRepository _checkListRepository;
  final ChecklistLifecycleManager _checklistLifecycleManager;
  final ChecklistOrganizationManager _organizationManager;

  bool get canUndoOrganizationChange => _organizationManager.canUndo;

  /// 获取所有的收藏夹
  Future<void> loadAllChecklistes() async {
    final checklistes = await _checkListRepository.getAllData();
    physicalChecklists = checklistes;
    folders = await _organizationManager.getFolders();

    allCheckLists = [
      for (final checklist in checklistes) convertToVO(checklist),
    ];

    notifyListeners();
  }

  //region 看起来不是很有用的convert
  Checklist convertToEntity(ChecklistVO vo) => Checklist(name: vo.name)
    ..id = vo.id
    ..colorValue = vo.color.toARGB32();

  ChecklistVO convertToVO(Checklist entity) => ChecklistVO(
    id: entity.id,
    name: entity.name,
    color: Color(entity.colorValue),
  );

  //endregion

  void updateCurChecklist(ChecklistVO checklist) {
    logger.i('updateCurChecklist 更新了 cur_checklist ！！');
    _currentCheckList = checklist;
    notifyListeners();
  }

  // Create a new belonging box
  Future<void> createChecklist(String name, Color color) async {
    await _checklistLifecycleManager.createChecklist(name, color.toARGB32());
    await loadAllChecklistes();
  }

  // Update an existing belonging box
  Future<void> updateChecklist(ChecklistVO checklist) async {
    final entity = await _checkListRepository.selectById(checklist.id);
    if (entity == null) return;
    entity
      ..name = checklist.name.trim()
      ..colorValue = checklist.color.toARGB32();
    await _checklistLifecycleManager.updateChecklist(entity);
    await loadAllChecklistes();
  }

  Future<List<ChecklistColumn>> columnsFor(int checklistId) =>
      _organizationManager.getColumns(checklistId);

  Future<void> createFolder(String name) async {
    await _organizationManager.createFolder(name);
    await loadAllChecklistes();
  }

  Future<void> renameFolder(int id, String name) async {
    await _organizationManager.renameFolder(id, name);
    await loadAllChecklistes();
  }

  Future<void> deleteFolder(int id) async {
    await _organizationManager.deleteFolder(id);
    await loadAllChecklistes();
  }

  Future<void> toggleFolder(ChecklistFolder folder) async {
    await _organizationManager.setFolderCollapsed(
      folder.id,
      !folder.isCollapsed,
    );
    await loadAllChecklistes();
  }

  Future<void> reorderFolders(List<int> ids) async {
    await _organizationManager.reorderFolders(ids);
    await loadAllChecklistes();
  }

  Future<void> moveChecklist(int checklistId, int? folderId) async {
    await _organizationManager.moveChecklist(checklistId, folderId);
    await loadAllChecklistes();
  }

  Future<void> reorderChecklists(int? folderId, List<int> ids) async {
    await _organizationManager.reorderChecklists(folderId, ids);
    await loadAllChecklistes();
  }

  Future<void> createColumn(int checklistId, String name) async {
    await _organizationManager.createColumn(checklistId, name);
    notifyListeners();
  }

  Future<void> renameColumn(int id, String name) async {
    await _organizationManager.renameColumn(id, name);
    notifyListeners();
  }

  Future<void> deleteColumn(int id) async {
    await _organizationManager.deleteColumn(id);
    notifyListeners();
  }

  Future<void> reorderColumns(int checklistId, List<int> ids) async {
    await _organizationManager.reorderColumns(checklistId, ids);
    notifyListeners();
  }

  Future<void> updateChecklistSettings(
    int checklistId, {
    ChecklistViewMode? viewMode,
    ChecklistSortMode? sortMode,
  }) async {
    await _organizationManager.updateChecklistSettings(
      checklistId,
      viewMode: viewMode,
      sortMode: sortMode,
    );
    await loadAllChecklistes();
  }

  Future<void> undoOrganizationChange() async {
    await _organizationManager.undoLastChange();
    await loadAllChecklistes();
  }

  // Delete a belonging box
  Future<void> deleteChecklist(ChecklistVO checkListVO) async {
    if (checkListVO.isToday || checkListVO.isInbox) {
      return; // Don't delete special "today" box
    }

    try {
      await _checklistLifecycleManager.deleteChecklist(
        checkListVO.id,
        name: checkListVO.name,
      );
      await loadAllChecklistes();

      // If we deleted the current box, switch to "today"
      if (_currentCheckList == checkListVO) {
        updateCurChecklist(AppConstants.todayCheckList);
      }
    } catch (e) {
      // Managed inside lifecycle manager
    }
  }
}
