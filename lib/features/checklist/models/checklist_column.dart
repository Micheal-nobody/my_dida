import 'package:isar_community/isar.dart';
import 'package:my_dida/shared/models/revertible_entity.dart';

part 'checklist_column.g.dart';

@Collection()
class ChecklistColumn extends RevertibleEntity {
  ChecklistColumn({
    required this.checklistId,
    required String name,
    this.sortOrder = 0,
  }) : name = name.trim();

  factory ChecklistColumn.fromJson(Map<String, dynamic> json) =>
      ChecklistColumn(
        checklistId: json['checklistId'] as int,
        name: json['name'] as String,
        sortOrder: json['sortOrder'] as int? ?? 0,
      )..id = json['id'] as int;

  @Index(
    composite: [CompositeIndex('name', caseSensitive: false)],
    unique: true,
  )
  int checklistId;
  String name;
  int sortOrder;

  @ignore
  @override
  String get displayName => name;

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'checklistId': checklistId,
    'name': name,
    'sortOrder': sortOrder,
  };
}
