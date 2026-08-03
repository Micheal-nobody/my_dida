import 'package:isar_community/isar.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';

mixin TaskQueryMixin {
  IsarCollection<Task> get collection;

  Future<List<Task>> selectByIds(List<int> ids) async {
    final tasks = await collection.getAll(ids);
    return tasks.whereType<Task>().toList();
  }

  // 获取所有数据
  Future<List<Task>> getAllData() async {
    final tasks = await collection.where().findAll();
    final activeTasks = tasks.where((task) => task.deletedAt == null).toList();
    return activeTasks;
  }

  Future<List<String>> getAllTags() async {
    final List<List<String>> tasks = await collection
        .filter()
        .tagsIsNotEmpty()
        .tagsProperty()
        .findAll();

    return tasks.expand((tags) => tags).toSet().toList();
  }

  Future<List<Task>> searchIncomplete(String query) async {
    final tasks = (await getAllData()).where((task) => !task.isDone).toList()
      ..sort((a, b) => b.id.compareTo(a.id));
    if (query.isEmpty) return tasks.take(10).toList();
    final normalized = query.toLowerCase();
    return tasks
        .where(
          (task) =>
              task.name.toLowerCase().contains(normalized) ||
              task.description.toLowerCase().contains(normalized),
        )
        .toList();
  }

  Future<List<Task>> search({
    required String query,
    required TaskVisibleRange statusFilter,
    required bool searchInText,
    required bool searchInSubtasks,
    required bool searchInNotes,
  }) async {
    if (query.isEmpty) return [];
    final tasks = await getAllData()
      ..sort((a, b) => b.id.compareTo(a.id));
    final normalized = query.toLowerCase();
    return tasks.where((task) {
      if (statusFilter == TaskVisibleRange.undone && task.isDone) return false;
      if (statusFilter == TaskVisibleRange.done && !task.isDone) return false;
      final searchAll = !searchInText && !searchInSubtasks && !searchInNotes;
      if ((searchInText || searchAll) &&
          task.name.toLowerCase().contains(normalized)) {
        return true;
      }
      if ((searchInNotes || searchAll) &&
          task.description.toLowerCase().contains(normalized)) {
        return true;
      }
      return (searchInSubtasks || searchAll) &&
          task.checkpoints.any(
            (checkpoint) => checkpoint.name.toLowerCase().contains(normalized),
          );
    }).toList();
  }
}
