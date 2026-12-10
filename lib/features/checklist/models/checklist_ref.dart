import 'dart:ui';

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';

part 'checklist_ref.freezed.dart';

/// 清单引用：以只读值对象统一表达智能清单与物理清单
@freezed
abstract class ChecklistRef with _$ChecklistRef {
  const factory ChecklistRef({
    required Id id,
    required String name,
    @Default(Color(0xFF000000)) Color color,
    @Default(ChecklistRole.normal) ChecklistRole role,
  }) = _ChecklistRef;

  factory ChecklistRef.fromEntity(Checklist entity) => ChecklistRef(
    id: entity.id,
    name: entity.name,
    color: entity.color,
    role: entity.role,
  );

  const ChecklistRef._(); // 为自定义 getter 提供私有构造函数

  bool get isSmartList => id < 0;

  bool get isToday => id == -1;

  bool get isTomorrow => id == -2;

  bool get isNextSevenDays => id == -3;

  bool get isAll => id == -4;

  bool get isCompleted => id == -5;

  bool get isTrash => id == -6;

  bool get isInbox => role == ChecklistRole.inbox;

  bool get supportsBoard => !isSmartList;
}
