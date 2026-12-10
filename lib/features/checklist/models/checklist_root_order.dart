import 'package:isar_community/isar.dart';

part 'checklist_root_order.g.dart';

/// 侧边栏自定义区 root 层条目的类型。
enum RootEntryKind { folder, checklist }

/// root 层的一个条目，按「类型 + id」唯一标识。
class RootEntry {
  const RootEntry.folder(this.id) : kind = RootEntryKind.folder;

  const RootEntry.checklist(this.id) : kind = RootEntryKind.checklist;

  final RootEntryKind kind;
  final int id;

  String get token => '${kind.name}:$id';

  static RootEntry? tryParse(String token) {
    final separator = token.indexOf(':');
    if (separator <= 0) return null;
    final id = int.tryParse(token.substring(separator + 1));
    if (id == null) return null;
    switch (token.substring(0, separator)) {
      case 'folder':
        return RootEntry.folder(id);
      case 'checklist':
        return RootEntry.checklist(id);
      default:
        return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is RootEntry && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);

  @override
  String toString() => token;
}

/// 侧边栏自定义区 root 层的统一顺序（文件夹与根级清单交错排列）。
///
/// 单例记录，[entries] 保存形如 `folder:3`、`checklist:7` 的令牌。
@Collection()
class ChecklistRootOrder {
  Id id = 1;

  List<String> entries = [];
}
