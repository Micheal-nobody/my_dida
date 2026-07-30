import 'dart:ui';

import 'package:isar_community/isar.dart';
import 'package:my_dida/shared/models/revertible_entity.dart';

part 'checklist.g.dart';

enum ChecklistRole { normal, inbox }

enum ChecklistViewMode { list, kanban }

enum ChecklistSortMode { custom, dueDate, priority, title }

/// 任务所属的家庭
@Collection()
class Checklist extends RevertibleEntity {
  // 任务列表中的任务

  Checklist({
    required String name,
    this.colorValue = 0xFFFF9800,
    this.folderId,
    this.role = ChecklistRole.normal,
    this.viewMode = ChecklistViewMode.list,
    this.sortMode = ChecklistSortMode.custom,
    this.sortOrder = 0,
  }) : name = name.trim();

  factory Checklist.fromJson(Map<String, dynamic> json) => Checklist(
    name: json['name'] as String,
    colorValue: json['colorValue'] as int,
    folderId: json['folderId'] as int?,
    role: ChecklistRole.values[json['role'] as int? ?? 0],
    viewMode: ChecklistViewMode.values[json['viewMode'] as int? ?? 0],
    sortMode: ChecklistSortMode.values[json['sortMode'] as int? ?? 0],
    sortOrder: json['sortOrder'] as int? ?? 0,
  )..id = json['id'] as int;

  @Index(caseSensitive: false, unique: true, replace: false)
  String name;
  int colorValue; // 任务列表的颜色

  @Index()
  int? folderId;
  @Index()
  @enumerated
  ChecklistRole role;
  @enumerated
  ChecklistViewMode viewMode;
  @enumerated
  ChecklistSortMode sortMode;
  int sortOrder;

  @ignore
  @override
  String get displayName => name;

  @ignore
  Color get color => Color(colorValue);

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'colorValue': colorValue,
    'folderId': folderId,
    'role': role.index,
    'viewMode': viewMode.index,
    'sortMode': sortMode.index,
    'sortOrder': sortOrder,
  };
}
