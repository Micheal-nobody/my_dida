import 'dart:ui';

import 'package:isar_community/isar.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/shared/models/revertible_entity.dart';

part 'checklist.g.dart';

enum ChecklistRole { normal, inbox }

enum ChecklistViewMode { list, kanban }

enum ChecklistSortMode {
  custom,
  dueDate,
  priority,
  title,
  createTime;

  String get label => switch (this) {
    ChecklistSortMode.custom => '自定义',
    ChecklistSortMode.dueDate => '任务时间',
    ChecklistSortMode.priority => '优先级',
    ChecklistSortMode.title => '标题',
    ChecklistSortMode.createTime => '按照时间来',
  };

  int Function(Task a, Task b) get comparator => switch (this) {
    ChecklistSortMode.dueDate => (a, b) {
      final pinResult = _pinFirst(a, b);
      if (pinResult != 0) return pinResult;
      if (a.scheduleAnchor == null && b.scheduleAnchor == null) return 0;
      if (a.scheduleAnchor == null) return 1;
      if (b.scheduleAnchor == null) return -1;
      return a.scheduleAnchor!.compareTo(b.scheduleAnchor!);
    },
    ChecklistSortMode.priority => (a, b) {
      final pinResult = _pinFirst(a, b);
      return pinResult != 0
          ? pinResult
          : b.priority.index.compareTo(a.priority.index);
    },
    ChecklistSortMode.title => (a, b) {
      final pinResult = _pinFirst(a, b);
      return pinResult != 0 ? pinResult : a.name.compareTo(b.name);
    },
    ChecklistSortMode.createTime => (a, b) {
      final pinResult = _pinFirst(a, b);
      return pinResult != 0 ? pinResult : b.id.compareTo(a.id);
    },
    ChecklistSortMode.custom => _pinFirst,
  };
}

int _pinFirst(Task a, Task b) {
  if (a.isPinned == b.isPinned) return 0;
  return a.isPinned ? -1 : 1;
}

/// 任务所属的家庭
@Collection()
class Checklist extends RevertibleEntity {
  // 任务列表中的任务

  Checklist({
    required String name,
    this.colorValue = 0xFFFF9800,
    this.folderId,
    this.role = ChecklistRole.normal,
    this.sortOrder = 0,
  }) : name = name.trim();

  factory Checklist.fromJson(Map<String, dynamic> json) => Checklist(
    name: json['name'] as String,
    colorValue: json['colorValue'] as int,
    folderId: json['folderId'] as int?,
    role: ChecklistRole.values[json['role'] as int? ?? 0],
    sortOrder: json['sortOrder'] as int? ?? 0,
  )..id = json['id'] as int;

  @Index(caseSensitive: false, unique: true)
  String name;
  int colorValue; // 任务列表的颜色

  @Index()
  int? folderId;
  @Index()
  @enumerated
  ChecklistRole role;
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
    'sortOrder': sortOrder,
  };
}
