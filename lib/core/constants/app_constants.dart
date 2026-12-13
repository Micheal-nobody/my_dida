import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';

/// Application-wide constants
class AppConstants {
  // Special IDs
  static const ChecklistRef todayCheckList = ChecklistRef(id: -1, name: '今天');
  static const ChecklistRef tomorrowCheckList = ChecklistRef(
    id: -2,
    name: '明天',
  );
  static const ChecklistRef nextSevenDaysCheckList = ChecklistRef(
    id: -3,
    name: '最近七天',
  );
  static const ChecklistRef allCheckList = ChecklistRef(id: -4, name: '所有');
  static const ChecklistRef completedCheckList = ChecklistRef(
    id: -5,
    name: '已完成',
  );
  static const ChecklistRef trashCheckList = ChecklistRef(id: -6, name: '垃圾桶');
  static const ChecklistRef defaultCheckList = ChecklistRef(
    id: 1,
    name: '收集箱',
    role: ChecklistRole.inbox,
  );
}
