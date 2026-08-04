import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';

extension TaskFilters on List<Task> {
  List<Task> filterByPriority(TaskPriority priority) =>
      where((t) => t.priority == priority).toList();

  List<Task> filterByIsDone(bool doFilter) =>
      doFilter ? where((t) => !t.isDone).toList() : this;

  List<Task> filterByChecklistIds({
    required bool isCustomMode,
    required List<int> visibleChecklistIds,
  }) {
    if (!isCustomMode) return this;
    return where((t) => visibleChecklistIds.contains(t.checklistId)).toList();
  }
}

class TaskFilter {
  static List<Task> sortTasks(List<Task> tasks, ChecklistSortMode sortBy) {
    tasks.sort(sortBy.comparator);
    return tasks;
  }

  static Map<String, List<Task>> groupTasks(
    List<Task> tasks,
    ChecklistGroupMode groupBy,
    List<ChecklistVO> allChecklists, {
    List<String> allTags = const [],
  }) {
    final Map<String, List<Task>> grouped = {'已置顶': []};
    final regularTasks = <Task>[];
    for (final task in tasks) {
      (task.isPinned ? grouped['已置顶']! : regularTasks).add(task);
    }

    if (groupBy == ChecklistGroupMode.none) {
      grouped['所有任务'] = regularTasks;
      return grouped;
    }

    if (groupBy == ChecklistGroupMode.priority) {
      for (final k in TaskPriority.values) {
        grouped[k.label] = [];
      }
      for (final t in regularTasks) {
        grouped[t.priority.label]!.add(t);
      }
      return grouped;
    }

    if (groupBy == ChecklistGroupMode.checklist) {
      final Map<int, String> checklistMap = {
        for (final cl in allChecklists) cl.id: cl.name,
      };
      for (final checklist in allChecklists) {
        grouped[checklist.name] = [];
      }
      for (final t in regularTasks) {
        final clName = checklistMap[t.checklistId] ?? '其他清单';
        grouped.putIfAbsent(clName, () => []).add(t);
      }
      return grouped;
    }

    if (groupBy == ChecklistGroupMode.tag) {
      for (final tag in allTags) {
        grouped[tag] = [];
      }
      grouped['无标签'] = [];
      for (final t in regularTasks) {
        if (t.tags.isNotEmpty) {
          grouped.putIfAbsent(t.tags.first, () => []).add(t);
        } else {
          grouped.putIfAbsent('无标签', () => []).add(t);
        }
      }
      return grouped;
    }

    if (groupBy == ChecklistGroupMode.date) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final tomorrow = today.add(const Duration(days: 1));
      final sevenDaysLater = today.add(const Duration(days: 7));

      grouped['已过期'] = [];
      grouped['更早'] = [];
      grouped['今天'] = [];
      grouped['明天'] = [];
      grouped['最近7天'] = [];
      grouped['稍后'] = [];
      grouped['无日期'] = [];

      for (final t in regularTasks) {
        if (t.scheduleAnchor == null) {
          grouped['无日期']!.add(t);
        } else {
          final date = DateTime(
            t.scheduleAnchor!.year,
            t.scheduleAnchor!.month,
            t.scheduleAnchor!.day,
          );
          if (date.isBefore(today)) {
            if (!t.isDone) {
              grouped['已过期']!.add(t);
            } else {
              grouped['更早']!.add(t);
            }
          } else if (date.isAtSameMomentAs(today)) {
            grouped['今天']!.add(t);
          } else if (date.isAtSameMomentAs(tomorrow)) {
            grouped['明天']!.add(t);
          } else if (date.isAfter(tomorrow) && date.isBefore(sevenDaysLater)) {
            grouped['最近7天']!.add(t);
          } else {
            grouped['稍后']!.add(t);
          }
        }
      }

      return grouped;
    }

    return grouped;
  }
}
