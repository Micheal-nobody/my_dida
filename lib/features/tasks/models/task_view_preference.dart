import 'package:isar_community/isar.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/repositories/task_query.dart';

part 'task_view_preference.g.dart';

@Collection()
class TaskViewPreference {
  TaskViewPreference({
    required this.checklistId,
    this.viewMode = TaskViewMode.list,
    this.groupBy = TaskGroupBy.date,
    this.sortBy = TaskSortBy.dueDate,
    this.visibleRange = TaskVisibleRange.undone,
  });

  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  int checklistId;

  @enumerated
  TaskViewMode viewMode;

  @enumerated
  TaskGroupBy groupBy;

  @enumerated
  TaskSortBy sortBy;

  @enumerated
  TaskVisibleRange visibleRange;
}
