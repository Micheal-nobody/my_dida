import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/models/checklist_root_order.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/repositories/checklist_repository.dart';
import 'package:my_dida/features/checklist/services/checklist_lifecycle_manager.dart';
import 'package:my_dida/features/checklist/services/checklist_organization_manager.dart';

///1、记录todoList页面当前所属收藏夹
class ChecklistProvider extends ChangeNotifier {
  ChecklistProvider({
    required ChecklistRepository checklistRepository,
    required ChecklistLifecycleManager checklistLifecycleManager,
    required ChecklistOrganizationManager organizationManager,
  }) : _checkListRepository = checklistRepository,
       _checklistLifecycleManager = checklistLifecycleManager,
       _organizationManager = organizationManager {
    loadAllChecklistes();
  }

  List<ChecklistVO> allCheckLists = [];
  List<Checklist> physicalChecklists = [];
  List<ChecklistFolder> folders = [];
  List<RootEntry> rootEntries = [];
  List<ChecklistColumn> currentColumns = [];

  ChecklistVO get currentCheckList => _currentCheckList;

  /// 注入 Repository，设置默认收藏夹为 “今天”
  ChecklistVO _currentCheckList = AppConstants.todayCheckList;
  final ChecklistRepository _checkListRepository;
  final ChecklistLifecycleManager _checklistLifecycleManager;
  final ChecklistOrganizationManager _organizationManager;

  bool get canUndoOrganizationChange => _organizationManager.canUndo;

  List<Checklist> get configurableChecklists =>
      List.unmodifiable(physicalChecklists);

  Checklist? get inboxChecklist => physicalChecklists
      .where((item) => item.role == ChecklistRole.inbox)
      .firstOrNull;

  List<Checklist> get rootChecklists => List.unmodifiable(
    physicalChecklists.where(
      (item) => item.role != ChecklistRole.inbox && item.folderId == null,
    ),
  );

  ChecklistVO getById(int? checklistId) {
    final checklist = allCheckLists.firstWhere(
      (item) => item.id == checklistId,
      orElse: () => allCheckLists.first,
    );

    return checklist;
  }

  List<Checklist> checklistsInFolder(int folderId) => List.unmodifiable(
    physicalChecklists.where((item) => item.folderId == folderId),
  );

  ChecklistFolder? folderById(int id) =>
      folders.where((item) => item.id == id).firstOrNull;

  Checklist? rootChecklistById(int id) =>
      rootChecklists.where((item) => item.id == id).firstOrNull;

  int checklistPosition(Checklist checklist) => _sortableSiblings(
    checklist.folderId,
  ).indexWhere((item) => item.id == checklist.id);

  int checklistSiblingCount(Checklist checklist) =>
      _sortableSiblings(checklist.folderId).length;

  Future<void> moveChecklistByOffset(Checklist checklist, int offset) async {
    final siblings = _sortableSiblings(checklist.folderId);
    final index = siblings.indexWhere((item) => item.id == checklist.id);
    final target = index + offset;
    if (index < 0 || target < 0 || target >= siblings.length) return;
    final ids = siblings.map((item) => item.id).toList();
    final id = ids.removeAt(index);
    ids.insert(target, id);
    await reorderChecklists(checklist.folderId, ids);
  }

  List<Checklist> _sortableSiblings(int? folderId) => physicalChecklists
      .where(
        (item) => item.role != ChecklistRole.inbox && item.folderId == folderId,
      )
      .toList();

  /// 获取所有的收藏夹
  Future<void> loadAllChecklistes() async {
    final checklistes = await _checkListRepository.getAllData();
    folders = await _organizationManager.getFolders();
    physicalChecklists = orderPhysicalChecklists(checklistes, folders);
    rootEntries = await _organizationManager.getRootEntries();

    allCheckLists = [
      for (final checklist in physicalChecklists) convertToVO(checklist),
    ];

    if (!_currentCheckList.isSmartList) {
      final refreshed = allCheckLists
          .where((item) => item.id == _currentCheckList.id)
          .firstOrNull;
      if (refreshed != null) _currentCheckList = refreshed;
      currentColumns = await columnsFor(_currentCheckList.id);
    } else {
      currentColumns = [];
    }

    notifyListeners();
  }

  static List<Checklist> orderPhysicalChecklists(
    Iterable<Checklist> checklists,
    List<ChecklistFolder> folders,
  ) {
    final folderOrder = {
      for (var index = 0; index < folders.length; index++)
        folders[index].id: index,
    };
    return checklists.toList()..sort((a, b) {
      if (a.role != b.role) {
        return a.role == ChecklistRole.inbox ? -1 : 1;
      }
      if (a.folderId == null && b.folderId != null) return -1;
      if (a.folderId != null && b.folderId == null) return 1;
      if (a.folderId != b.folderId) {
        return (folderOrder[a.folderId] ?? 0).compareTo(
          folderOrder[b.folderId] ?? 0,
        );
      }
      return a.sortOrder.compareTo(b.sortOrder);
    });
  }

  ChecklistVO convertToVO(Checklist entity) => ChecklistVO(
    id: entity.id,
    name: entity.name,
    color: Color(entity.colorValue),
    role: entity.role,
  );

  void updateCurChecklist(ChecklistVO checklist) {
    _currentCheckList = checklist;
    if (checklist.isSmartList) {
      currentColumns = [];
    } else {
      unawaited(_loadCurrentColumns(checklist));
    }
    notifyListeners();
  }

  Future<void> _loadCurrentColumns(ChecklistVO checklist) async {
    final columns = await columnsFor(checklist.id);
    if (_currentCheckList.id != checklist.id) return;
    currentColumns = columns;
    notifyListeners();
  }

  Future<void> createChecklist(String name, Color color) async {
    await _checklistLifecycleManager.createChecklist(name, color.toARGB32());
    await loadAllChecklistes();
  }

  Future<void> updateChecklist(ChecklistVO checklist) async {
    final entity = await _checkListRepository.selectById(checklist.id);
    if (entity == null) {
      throw const ChecklistException('清单不存在，无法保存修改');
    }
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

  Future<void> toggleFolder(
    ChecklistFolder folder, {
    bool notify = true,
  }) async {
    await _organizationManager.setFolderCollapsed(
      folder.id,
      !folder.isCollapsed,
    );
    // 直接更新内存中对应的 folder 状态，以防止外部未调用 notify 时内存状态不一致
    final index = folders.indexWhere((item) => item.id == folder.id);
    if (index != -1) {
      folders[index].isCollapsed = !folder.isCollapsed;
    }
    if (notify) {
      await loadAllChecklistes();
    }
  }

  Future<void> reorderFolders(List<int> ids) async {
    await _organizationManager.reorderFolders(ids);
    await loadAllChecklistes();
  }

  Future<void> moveFolderByOffset(ChecklistFolder folder, int offset) async {
    final index = folders.indexWhere((item) => item.id == folder.id);
    final target = index + offset;
    if (index < 0 || target < 0 || target >= folders.length) return;
    final ids = folders.map((item) => item.id).toList();
    final id = ids.removeAt(index);
    ids.insert(target, id);
    await reorderFolders(ids);
  }

  Future<void> moveChecklist(int checklistId, int? folderId) async {
    await _organizationManager.moveChecklist(checklistId, folderId);
    await loadAllChecklistes();
  }

  Future<void> reorderRootEntries(List<RootEntry> entries) async {
    await _organizationManager.reorderRootEntries(entries);
    await loadAllChecklistes();
  }

  Future<void> moveChecklistToRootAt(int checklistId, int targetIndex) async {
    await _organizationManager.moveChecklistToRootAt(checklistId, targetIndex);
    await loadAllChecklistes();
  }

  Future<void> moveChecklistToFolder(int checklistId, int folderId) async {
    await _organizationManager.moveChecklist(checklistId, folderId);
    await loadAllChecklistes();
  }

  Future<void> reorderChecklists(int? folderId, List<int> ids) async {
    await _organizationManager.reorderChecklists(folderId, ids);
    await loadAllChecklistes();
  }

  Future<void> createColumn(int checklistId, String name) async {
    await _organizationManager.createColumn(checklistId, name);
    if (_currentCheckList.id == checklistId) {
      currentColumns = await columnsFor(checklistId);
    }
    notifyListeners();
  }

  Future<void> renameColumn(int id, String name) async {
    await _organizationManager.renameColumn(id, name);
    if (!_currentCheckList.isSmartList) {
      currentColumns = await columnsFor(_currentCheckList.id);
    }
    notifyListeners();
  }

  Future<void> deleteColumn(int id) async {
    await _organizationManager.deleteColumn(id);
    if (!_currentCheckList.isSmartList) {
      currentColumns = await columnsFor(_currentCheckList.id);
    }
    notifyListeners();
  }

  Future<void> reorderColumns(int checklistId, List<int> ids) async {
    await _organizationManager.reorderColumns(checklistId, ids);
    if (_currentCheckList.id == checklistId) {
      currentColumns = await columnsFor(checklistId);
    }
    notifyListeners();
  }

  Future<void> moveColumnByOffset(
    int checklistId,
    List<ChecklistColumn> columns,
    ChecklistColumn column,
    int offset,
  ) async {
    final index = columns.indexWhere((item) => item.id == column.id);
    final target = index + offset;
    if (index < 0 || target < 0 || target >= columns.length) return;
    final ids = columns.map((item) => item.id).toList();
    final id = ids.removeAt(index);
    ids.insert(target, id);
    await reorderColumns(checklistId, ids);
  }

  Future<void> undoOrganizationChange() async {
    await _organizationManager.undoLastChange();
    await loadAllChecklistes();
  }

  Future<void> deleteChecklist(ChecklistVO checkListVO) async {
    if (checkListVO.isToday || checkListVO.isInbox) {
      return;
    }

    try {
      await _checklistLifecycleManager.deleteChecklist(
        checkListVO.id,
        name: checkListVO.name,
      );
      await loadAllChecklistes();

      if (_currentCheckList == checkListVO) {
        updateCurChecklist(AppConstants.todayCheckList);
      }
    } on Exception {}
  }
}
