import 'package:isar_community/isar.dart';
import 'package:my_dida/shared/models/revertible_entity.dart';

part 'checklist_folder.g.dart';

@Collection()
class ChecklistFolder extends RevertibleEntity {
  ChecklistFolder({
    required String name,
    this.sortOrder = 0,
    this.isCollapsed = false,
  }) : name = name.trim();

  factory ChecklistFolder.fromJson(Map<String, dynamic> json) =>
      ChecklistFolder(
        name: json['name'] as String,
        sortOrder: json['sortOrder'] as int? ?? 0,
        isCollapsed: json['isCollapsed'] as bool? ?? false,
      )..id = json['id'] as int;

  @Index(caseSensitive: false, unique: true, replace: false)
  String name;
  int sortOrder;
  bool isCollapsed;

  @ignore
  @override
  String get displayName => name;

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sortOrder': sortOrder,
    'isCollapsed': isCollapsed,
  };
}
