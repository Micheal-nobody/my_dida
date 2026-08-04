import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';

/// 在全量导入或清空数据库后，统一重建各功能的内存视图。
class DataRefreshCoordinator {
  DataRefreshCoordinator({
    required ChecklistProvider checklistProvider,
    required TaskPageProvider taskPageProvider,
    required PomodoroProvider pomodoroProvider,
  }) : _checklistProvider = checklistProvider,
       _taskPageProvider = taskPageProvider,
       _pomodoroProvider = pomodoroProvider;

  final ChecklistProvider _checklistProvider;
  final TaskPageProvider _taskPageProvider;
  final PomodoroProvider _pomodoroProvider;

  Future<void> refreshAfterDatabaseReplacement() async {
    await _checklistProvider.loadAllChecklistes();
    _checklistProvider.updateCurChecklist(AppConstants.todayCheckList);
    await _taskPageProvider.updateChecklistState(
      AppConstants.todayCheckList,
      _checklistProvider.allCheckLists,
    );
    await _pomodoroProvider.loadPomodoros();
  }
}
