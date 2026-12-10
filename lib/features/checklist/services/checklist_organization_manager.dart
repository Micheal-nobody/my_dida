import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/models/checklist_root_order.dart';
import 'package:my_dida/features/checklist/services/checklist_column_membership_port.dart';

/// 物理清单组织结构的唯一写入入口。
///
/// 每次公开变更和对应撤销都在单个 Isar 事务中完成。只保留最近一次组织
/// 变更，避免重新引入已经移除的全局操作历史功能。
class ChecklistOrganizationManager {
  ChecklistOrganizationManager({
    Isar? isar,
    ChecklistColumnMembershipPort? columnMembershipPort,
  }) : _isar = isar ?? getIt<Isar>(),
       _columnMembershipPort =
           columnMembershipPort ?? getIt<ChecklistColumnMembershipPort>();

  static const int orderGap = 65536;
  static const int _rootOrderId = 1;
  final Isar _isar;
  final ChecklistColumnMembershipPort _columnMembershipPort;
  Future<void> Function()? _undo;

  bool get canUndo => _undo != null;

  Future<void> undoLastChange() async {
    final undo = _undo;
    if (undo == null) return;
    await undo();
    _undo = null;
  }

  Future<ChecklistFolder> createFolder(String name) async {
    final normalized = _requiredName(name, '文件夹');
    await _ensureFolderNameAvailable(normalized);
    final folders = await getFolders();
    final folder = ChecklistFolder(
      name: normalized,
      sortOrder: _appendOrder(folders.map((item) => item.sortOrder)),
    );
    await _isar.writeTxn(() async => _isar.checklistFolders.put(folder));
    _undo = () =>
        _isar.writeTxn(() async => _isar.checklistFolders.delete(folder.id));
    return folder;
  }

  Future<void> renameFolder(int folderId, String name) async {
    final normalized = _requiredName(name, '文件夹');
    final folder = await _folder(folderId);
    await _ensureFolderNameAvailable(normalized, excludingId: folderId);
    final previous = folder.name;
    folder.name = normalized;
    await _isar.writeTxn(() async => _isar.checklistFolders.put(folder));
    _undo = () => _isar.writeTxn(() async {
      final current = await _isar.checklistFolders.get(folderId);
      if (current != null) {
        current.name = previous;
        await _isar.checklistFolders.put(current);
      }
    });
  }

  Future<void> setFolderCollapsed(int folderId, bool collapsed) async {
    final folder = await _folder(folderId);
    final previous = folder.isCollapsed;
    folder.isCollapsed = collapsed;
    await _isar.writeTxn(() async => _isar.checklistFolders.put(folder));
    _undo = () => _isar.writeTxn(() async {
      final current = await _isar.checklistFolders.get(folderId);
      if (current != null) {
        current.isCollapsed = previous;
        await _isar.checklistFolders.put(current);
      }
    });
  }

  Future<void> reorderFolders(List<int> orderedIds) async {
    final folders = await getFolders();
    _validateExactIds(orderedIds, folders.map((item) => item.id), '文件夹');
    final previous = {for (final item in folders) item.id: item.sortOrder};
    await _isar.writeTxn(() async {
      for (var index = 0; index < orderedIds.length; index++) {
        final folder = folders.firstWhere(
          (item) => item.id == orderedIds[index],
        );
        folder.sortOrder = index * orderGap;
      }
      await _isar.checklistFolders.putAll(folders);
    });
    _undo = () => _restoreFolderOrders(previous);
  }

  Future<void> deleteFolder(int folderId) async {
    final folder = await _folder(folderId);
    final members = await _isar.checklists
        .where()
        .folderIdEqualTo(folderId)
        .sortBySortOrder()
        .findAll();
    final root = await getChecklists(folderId: null);
    final start = _appendOrder(root.map((item) => item.sortOrder));
    final memberState = {
      for (final item in members) item.id: (item.folderId, item.sortOrder),
    };
    await _isar.writeTxn(() async {
      for (var index = 0; index < members.length; index++) {
        members[index]
          ..folderId = null
          ..sortOrder = start + index * orderGap;
      }
      await _isar.checklists.putAll(members);
      await _isar.checklistFolders.delete(folderId);
    });
    _undo = () => _isar.writeTxn(() async {
      await _isar.checklistFolders.put(folder);
      for (final item in members) {
        final state = memberState[item.id]!;
        item
          ..folderId = state.$1
          ..sortOrder = state.$2;
      }
      await _isar.checklists.putAll(members);
    });
  }

  Future<void> moveChecklist(int checklistId, int? targetFolderId) async {
    final checklist = await _checklist(checklistId);
    if (checklist.role == ChecklistRole.inbox) {
      throw const ChecklistException('收集箱不能移入文件夹');
    }
    if (targetFolderId != null) await _folder(targetFolderId);
    final previousFolderId = checklist.folderId;
    final previousOrder = checklist.sortOrder;
    final siblings = await getChecklists(folderId: targetFolderId);
    checklist
      ..folderId = targetFolderId
      ..sortOrder = _appendOrder(siblings.map((item) => item.sortOrder));
    await _isar.writeTxn(() async => _isar.checklists.put(checklist));
    _undo = () => _isar.writeTxn(() async {
      final current = await _isar.checklists.get(checklistId);
      if (current != null) {
        current
          ..folderId = previousFolderId
          ..sortOrder = previousOrder;
        await _isar.checklists.put(current);
      }
    });
  }

  Future<void> reorderChecklists(int? folderId, List<int> orderedIds) async {
    if (folderId != null) await _folder(folderId);
    final items = (await getChecklists(
      folderId: folderId,
    )).where((item) => item.role != ChecklistRole.inbox).toList();
    _validateExactIds(orderedIds, items.map((item) => item.id), '清单');
    final previous = {for (final item in items) item.id: item.sortOrder};
    await _isar.writeTxn(() async {
      for (var index = 0; index < orderedIds.length; index++) {
        items.firstWhere((item) => item.id == orderedIds[index]).sortOrder =
            index * orderGap;
      }
      await _isar.checklists.putAll(items);
    });
    _undo = () => _restoreChecklistOrders(previous);
  }

  /// 读取 root 层统一顺序，并与实际文件夹、根级清单对账。
  ///
  /// 旧数据没有顺序记录时，按「文件夹在前、根级清单在后」追加，保持升级前
  /// 的视觉顺序；失效令牌会被丢弃，缺失条目会被追加。
  Future<List<RootEntry>> getRootEntries() async {
    final folders = await getFolders();
    final rootChecklists = await _rootChecklists();
    final validTokens = <String>{
      for (final folder in folders) RootEntry.folder(folder.id).token,
      for (final checklist in rootChecklists)
        RootEntry.checklist(checklist.id).token,
    };
    final stored = await _isar.checklistRootOrders.get(_rootOrderId);
    final tokens = <String>[];
    final seen = <String>{};
    for (final token in stored?.entries ?? const <String>[]) {
      if (validTokens.contains(token) && seen.add(token)) tokens.add(token);
    }
    for (final folder in folders) {
      final token = RootEntry.folder(folder.id).token;
      if (seen.add(token)) tokens.add(token);
    }
    for (final checklist in rootChecklists) {
      final token = RootEntry.checklist(checklist.id).token;
      if (seen.add(token)) tokens.add(token);
    }
    if (stored == null || !_sameTokens(stored.entries, tokens)) {
      await _writeRootOrder(tokens);
    }
    return [
      for (final token in tokens)
        if (RootEntry.tryParse(token) case final entry?) entry,
    ];
  }

  Future<void> reorderRootEntries(List<RootEntry> ordered) async {
    final folders = await getFolders();
    final rootChecklists = await _rootChecklists();
    final expected = <String>{
      for (final folder in folders) RootEntry.folder(folder.id).token,
      for (final checklist in rootChecklists)
        RootEntry.checklist(checklist.id).token,
    };
    final tokens = ordered.map((entry) => entry.token).toList();
    if (tokens.length != expected.length ||
        tokens.toSet().length != tokens.length ||
        !tokens.every(expected.contains)) {
      throw const ChecklistException('root 排序必须包含当前全部文件夹和根级清单且不能重复');
    }
    final previous = await _currentRootTokens();
    await _writeRootOrder(tokens);
    _undo = () => _writeRootOrder(previous);
  }

  /// 把清单移回 root 层并插入到指定位置。
  Future<void> moveChecklistToRootAt(int checklistId, int targetIndex) async {
    final checklist = await _checklist(checklistId);
    if (checklist.role == ChecklistRole.inbox) {
      throw const ChecklistException('收集箱不能移动到根级排序');
    }
    final rootChecklists = await _rootChecklists();
    final previousFolderId = checklist.folderId;
    final previousOrder = checklist.sortOrder;
    final previousTokens = await _currentRootTokens();
    final tokens = (await getRootEntries())
        .map((entry) => entry.token)
        .toList();
    final token = RootEntry.checklist(checklistId).token;
    tokens.remove(token);
    final index = targetIndex.clamp(0, tokens.length);
    tokens.insert(index, token);
    checklist
      ..folderId = null
      ..sortOrder = _appendOrder(
        rootChecklists
            .where((item) => item.id != checklistId)
            .map((item) => item.sortOrder),
      );
    await _isar.writeTxn(() async {
      await _isar.checklists.put(checklist);
      await _isar.checklistRootOrders.put(
        ChecklistRootOrder()
          ..id = _rootOrderId
          ..entries = tokens,
      );
    });
    _undo = () => _isar.writeTxn(() async {
      final current = await _isar.checklists.get(checklistId);
      if (current != null) {
        current
          ..folderId = previousFolderId
          ..sortOrder = previousOrder;
        await _isar.checklists.put(current);
      }
      await _isar.checklistRootOrders.put(
        ChecklistRootOrder()
          ..id = _rootOrderId
          ..entries = previousTokens,
      );
    });
  }

  Future<ChecklistColumn> createColumn(int checklistId, String name) async {
    await _checklist(checklistId);
    final normalized = _requiredName(name, '看板列');
    await _ensureColumnNameAvailable(checklistId, normalized);
    final columns = await getColumns(checklistId);
    final column = ChecklistColumn(
      checklistId: checklistId,
      name: normalized,
      sortOrder: _appendOrder(columns.map((item) => item.sortOrder)),
    );
    await _isar.writeTxn(() async => _isar.checklistColumns.put(column));
    _undo = () =>
        _isar.writeTxn(() async => _isar.checklistColumns.delete(column.id));
    return column;
  }

  Future<void> renameColumn(int columnId, String name) async {
    final column = await _column(columnId);
    final normalized = _requiredName(name, '看板列');
    await _ensureColumnNameAvailable(
      column.checklistId,
      normalized,
      excludingId: columnId,
    );
    final previous = column.name;
    column.name = normalized;
    await _isar.writeTxn(() async => _isar.checklistColumns.put(column));
    _undo = () => _isar.writeTxn(() async {
      final current = await _isar.checklistColumns.get(columnId);
      if (current != null) {
        current.name = previous;
        await _isar.checklistColumns.put(current);
      }
    });
  }

  Future<void> reorderColumns(int checklistId, List<int> orderedIds) async {
    final columns = await getColumns(checklistId);
    _validateExactIds(orderedIds, columns.map((item) => item.id), '看板列');
    final previous = {for (final item in columns) item.id: item.sortOrder};
    await _isar.writeTxn(() async {
      for (var index = 0; index < orderedIds.length; index++) {
        columns.firstWhere((item) => item.id == orderedIds[index]).sortOrder =
            index * orderGap;
      }
      await _isar.checklistColumns.putAll(columns);
    });
    _undo = () => _restoreColumnOrders(previous);
  }

  Future<void> deleteColumn(int columnId) async {
    final column = await _column(columnId);
    final membershipSnapshot = await _columnMembershipPort
        .captureForColumnDeletion(column.checklistId, columnId);
    await _isar.writeTxn(() async {
      await _columnMembershipPort.moveToUngrouped(membershipSnapshot);
      await _isar.checklistColumns.delete(columnId);
    });
    _undo = () => _isar.writeTxn(() async {
      await _isar.checklistColumns.put(column);
      await _columnMembershipPort.restore(membershipSnapshot);
    });
  }

  Future<List<ChecklistFolder>> getFolders() async {
    final items = await _isar.checklistFolders.where().findAll();
    items.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return items;
  }

  Future<List<Checklist>> getChecklists({required int? folderId}) async {
    final items = await _isar.checklists.where().findAll();
    final filtered = items.where((item) => item.folderId == folderId).toList();
    filtered.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return filtered;
  }

  Future<List<ChecklistColumn>> getColumns(int checklistId) async {
    final items = await _isar.checklistColumns
        .where()
        .checklistIdEqualToAnyName(checklistId)
        .findAll();
    items.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return items;
  }

  int _appendOrder(Iterable<int> orders) {
    if (orders.isEmpty) return 0;
    return orders.reduce((a, b) => a > b ? a : b) + orderGap;
  }

  Future<List<Checklist>> _rootChecklists() async {
    final items = await getChecklists(folderId: null);
    return items.where((item) => item.role != ChecklistRole.inbox).toList();
  }

  Future<List<String>> _currentRootTokens() async {
    final stored = await _isar.checklistRootOrders.get(_rootOrderId);
    return List<String>.from(stored?.entries ?? const <String>[]);
  }

  Future<void> _writeRootOrder(List<String> tokens) async {
    await _isar.writeTxn(() async {
      await _isar.checklistRootOrders.put(
        ChecklistRootOrder()
          ..id = _rootOrderId
          ..entries = tokens,
      );
    });
  }

  bool _sameTokens(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }

  String _requiredName(String value, String label) {
    final normalized = value.trim();
    if (normalized.isEmpty) throw ChecklistException('$label名称不能为空');
    return normalized;
  }

  Future<ChecklistFolder> _folder(int id) async {
    final value = await _isar.checklistFolders.get(id);
    if (value == null) throw const ChecklistException('清单文件夹不存在');
    return value;
  }

  Future<Checklist> _checklist(int id) async {
    final value = await _isar.checklists.get(id);
    if (value == null) throw const ChecklistException('清单不存在');
    return value;
  }

  Future<ChecklistColumn> _column(int id) async {
    final value = await _isar.checklistColumns.get(id);
    if (value == null) throw const ChecklistException('看板列不存在');
    return value;
  }

  Future<void> _ensureFolderNameAvailable(
    String name, {
    int? excludingId,
  }) async {
    final normalized = name.toLowerCase();
    final folders = await _isar.checklistFolders.where().findAll();
    if (folders.any(
      (item) =>
          item.id != excludingId &&
          item.name.trim().toLowerCase() == normalized,
    )) {
      throw const ChecklistException('清单文件夹名称已存在');
    }
  }

  Future<void> _ensureColumnNameAvailable(
    int checklistId,
    String name, {
    int? excludingId,
  }) async {
    final normalized = name.toLowerCase();
    final columns = await getColumns(checklistId);
    if (columns.any(
      (item) =>
          item.id != excludingId &&
          item.name.trim().toLowerCase() == normalized,
    )) {
      throw const ChecklistException('同一清单内的看板列名称不能重复');
    }
  }

  void _validateExactIds(
    List<int> actual,
    Iterable<int> expected,
    String label,
  ) {
    final expectedSet = expected.toSet();
    if (actual.length != expectedSet.length ||
        actual.toSet().length != actual.length ||
        !actual.every(expectedSet.contains)) {
      throw ChecklistException('$label排序必须包含当前容器的全部成员且不能重复');
    }
  }

  Future<void> _restoreFolderOrders(Map<int, int> state) =>
      _isar.writeTxn(() async {
        final values = await _isar.checklistFolders.getAll(state.keys.toList());
        final existing = values.whereType<ChecklistFolder>().toList();
        for (final item in existing) item.sortOrder = state[item.id]!;
        await _isar.checklistFolders.putAll(existing);
      });

  Future<void> _restoreChecklistOrders(Map<int, int> state) =>
      _isar.writeTxn(() async {
        final values = await _isar.checklists.getAll(state.keys.toList());
        final existing = values.whereType<Checklist>().toList();
        for (final item in existing) item.sortOrder = state[item.id]!;
        await _isar.checklists.putAll(existing);
      });

  Future<void> _restoreColumnOrders(Map<int, int> state) =>
      _isar.writeTxn(() async {
        final values = await _isar.checklistColumns.getAll(state.keys.toList());
        final existing = values.whereType<ChecklistColumn>().toList();
        for (final item in existing) item.sortOrder = state[item.id]!;
        await _isar.checklistColumns.putAll(existing);
      });
}
