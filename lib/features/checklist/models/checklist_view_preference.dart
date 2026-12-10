import 'package:isar_community/isar.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';

part 'checklist_view_preference.g.dart';

@Collection()
class ChecklistViewPreference {
  ChecklistViewPreference({
    required this.checklistId,
    required this.viewMode,
    required this.groupMode,
    required this.sortMode,
    required this.visibleRange,
  });

  factory ChecklistViewPreference.defaultsFor(ChecklistRef checklist) {
    if (checklist.isCompleted) {
      return ChecklistViewPreference(
        checklistId: checklist.id,
        viewMode: ChecklistViewMode.list,
        groupMode: ChecklistGroupMode.date,
        sortMode: ChecklistSortMode.dueDate,
        visibleRange: TaskVisibleRange.done,
      );
    }
    if (checklist.isTrash) {
      return ChecklistViewPreference(
        checklistId: checklist.id,
        viewMode: ChecklistViewMode.list,
        groupMode: ChecklistGroupMode.none,
        sortMode: ChecklistSortMode.custom,
        visibleRange: TaskVisibleRange.all,
      );
    }
    return ChecklistViewPreference(
      checklistId: checklist.id,
      viewMode: ChecklistViewMode.list,
      groupMode: checklist.isSmartList
          ? ChecklistGroupMode.date
          : ChecklistGroupMode.none,
      sortMode: checklist.isSmartList
          ? ChecklistSortMode.dueDate
          : ChecklistSortMode.custom,
      visibleRange: TaskVisibleRange.undone,
    );
  }

  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  int checklistId;

  @enumerated
  ChecklistViewMode viewMode;

  @enumerated
  ChecklistGroupMode groupMode;

  @enumerated
  ChecklistSortMode sortMode;

  @enumerated
  TaskVisibleRange visibleRange;
}
