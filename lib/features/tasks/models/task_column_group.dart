import 'package:my_dida/features/tasks/models/task.dart';

class TaskColumnGroup {
  TaskColumnGroup({
    required this.columnId,
    required this.title,
    this.isPinnedGroup = false,
  });

  final int? columnId;
  final String title;
  final bool isPinnedGroup;
  final List<Task> tasks = [];
}
