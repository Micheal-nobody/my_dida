import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_view_preference.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';

void main() {
  group('ChecklistViewPreference 默认值', () {
    test('物理清单默认使用列表、自定义分组、自定义排序和未完成范围', () {
      final preference = ChecklistViewPreference.defaultsFor(
        const ChecklistRef(id: 41, name: '工作'),
      );

      expect(preference.viewMode, ChecklistViewMode.list);
      expect(preference.groupMode, ChecklistGroupMode.none);
      expect(preference.sortMode, ChecklistSortMode.custom);
      expect(preference.visibleRange, TaskVisibleRange.undone);
    });

    test('常规智能清单默认按日期和任务时间呈现未完成任务', () {
      final preference = ChecklistViewPreference.defaultsFor(
        AppConstants.todayCheckList,
      );

      expect(preference.viewMode, ChecklistViewMode.list);
      expect(preference.groupMode, ChecklistGroupMode.date);
      expect(preference.sortMode, ChecklistSortMode.dueDate);
      expect(preference.visibleRange, TaskVisibleRange.undone);
    });

    test('已完成和垃圾箱使用固定可见范围', () {
      expect(
        ChecklistViewPreference.defaultsFor(
          AppConstants.completedCheckList,
        ).visibleRange,
        TaskVisibleRange.done,
      );
      expect(
        ChecklistViewPreference.defaultsFor(
          AppConstants.trashCheckList,
        ).visibleRange,
        TaskVisibleRange.all,
      );
    });
  });
}
