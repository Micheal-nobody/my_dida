import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/router/go_router.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/checklist/widgets/add_checklist_dialog.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/settings/widgets/sort_and_group_dialog.dart';
import 'package:my_dida/features/settings/widgets/visible_range_dialog.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_column_group.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/features/tasks/widgets/task/task_batch_action_bar.dart';
import 'package:my_dida/features/tasks/widgets/task/task_kanban_view.dart';
import 'package:my_dida/features/tasks/widgets/task/task_list_view.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/add_task_bottom_sheet.dart';
import 'package:my_dida/shared/widgets/dialog_utils.dart';
import 'package:provider/provider.dart';

class TaskPage extends StatefulWidget {
  const TaskPage({super.key});

  @override
  State<StatefulWidget> createState() => _TaskPageState();
}

class _TaskPageState extends State<TaskPage> {
  Task _createInitialTask(ChecklistVO checklist) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final scheduledDate = switch (checklist.id) {
      -1 => today,
      -2 => today.add(const Duration(days: 1)),
      -3 => today,
      _ => null,
    };

    return Task(
      name: '',
      checklistId: checklist.isSmartList
          ? AppConstants.defaultCheckList.id
          : checklist.id,
      initialTime: TaskTime(startTime: scheduledDate, isAllDay: true),
    );
  }

  AppBar _buildSelectionAppBar(TaskPageProvider provider) => AppBar(
    backgroundColor: Theme.of(context).colorScheme.primary,
    leading: IconButton(
      icon: Icon(Icons.close, color: Theme.of(context).colorScheme.onSurface),
      onPressed: provider.clearSelection,
    ),
    title: Text(
      '已选择 ${provider.selectedTaskCount} 项',
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 20,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final checklistProvider = Provider.of<ChecklistProvider>(context);
    final currentChecklist = checklistProvider.currentCheckList;
    final allChecklists = checklistProvider.allCheckLists;
    final taskPageProvider = Provider.of<TaskPageProvider>(context);

    return PopScope(
      canPop: !taskPageProvider.isSelectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && taskPageProvider.isSelectionMode) {
          taskPageProvider.clearSelection();
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        drawerEnableOpenDragGesture: false,
        endDrawerEnableOpenDragGesture: false,
        appBar: taskPageProvider.isSelectionMode
            ? _buildSelectionAppBar(taskPageProvider)
            : AppBar(
                backgroundColor: Theme.of(context).colorScheme.primary,
                title: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.menu,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                      onPressed: () =>
                          shellScaffoldKey.currentState?.openDrawer(),
                    ),
                    Text(
                      currentChecklist.name,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    icon: Icon(
                      Icons.search,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    onPressed: () => context.push('/search'),
                  ),
                  IconButton(
                    icon: Icon(
                      taskPageProvider.viewState.viewMode ==
                              ChecklistViewMode.list
                          ? Icons.list
                          : Icons.dashboard,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    onPressed: () => taskPageProvider.setViewMode(
                            taskPageProvider.viewState.viewMode == ChecklistViewMode.list
                                ? ChecklistViewMode.kanban
                                : ChecklistViewMode.list
                            )
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    onSelected: (value) async {
                      if (value == 'sort_group') {
                        SortAndGroupDialog.show(context);
                      } else if (value == 'visible_range') {
                        VisibleRangeDialog.show(context);
                      } else if (value == 'list_settings') {
                        if (!currentChecklist.isToday &&
                            !currentChecklist.isInbox) {
                          await showDialog(
                            context: context,
                            builder: (context) =>
                                AddChecklistDialog(checklist: currentChecklist),
                          );
                        }
                      } else if (value == 'delete_list') {
                        if (!currentChecklist.isToday &&
                            !currentChecklist.isInbox) {
                          final confirmed = await DialogUtils.showConfirmDialog(
                            context: context,
                            title: '删除清单',
                            content: '确认要删除清单 "${currentChecklist.name}" 吗？',
                            confirmText: '删除',
                            isDestructive: true,
                          );
                          if (confirmed == true && context.mounted) {
                            await checklistProvider.deleteChecklist(
                              currentChecklist,
                            );
                          }
                        }
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'sort_group',
                        child: Row(
                          children: [
                            Icon(
                              Icons.sort,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            const Text('排序与分组'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'visible_range',
                        child: Row(
                          children: [
                            Icon(
                              Icons.visibility,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            const Text('可见范围'),
                          ],
                        ),
                      ),
                      if (!currentChecklist.isToday ||
                          currentChecklist.isInbox) ...[
                        PopupMenuItem(
                          value: 'list_settings',
                          child: Row(
                            children: [
                              Icon(
                                Icons.settings,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              const Text('清单设置'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete_list',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_forever,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '放入垃圾桶',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),

        body: Consumer3<TaskPageProvider, HabitProvider, ChecklistProvider>(
          builder:
              (context, pageProvider, habitProvider, checklistProvider, _) {
                final isTodayTasks =
                    currentChecklist.id == AppConstants.todayCheckList.id;
                final groupedTasks = pageProvider.getGroupedCurrentTasks();
                final physicalGroups = pageProvider.getPhysicalTaskGroups(
                  checklistProvider.currentColumns,
                );

                final groups =
                    pageProvider.viewState.groupBy == ChecklistGroupMode.none
                    ? physicalGroups
                    : groupedTasks.entries
                          .map(
                            (entry) => TaskColumnGroup(
                              columnId: null,
                              title: entry.key,
                            )..tasks.addAll(entry.value),
                          )
                          .toList();

                if (taskPageProvider.viewState.viewMode ==
                    ChecklistViewMode.kanban) {
                  return TaskKanbanView(
                    groups: groups,
                    currentChecklist: currentChecklist,
                  );
                }

                return TaskListView(
                  groupedTasks: groupedTasks,
                  allChecklists: allChecklists,
                  currentChecklist: currentChecklist,
                  isTodayTasks: isTodayTasks,
                  physicalGroups: physicalGroups,
                  onSwipeRightOnBlank: () =>
                      shellScaffoldKey.currentState?.openDrawer(),
                );
              },
        ),

        bottomNavigationBar: taskPageProvider.isSelectionMode
            ? TaskBatchActionBar(
                orderedTasks: taskPageProvider.orderedVisibleTasks(
                  checklistProvider.currentColumns,
                ),
              )
            : null,
        floatingActionButton: taskPageProvider.isSelectionMode
            ? null
            : FloatingActionButton(
                backgroundColor: Theme.of(context).colorScheme.primary,
                shape: const CircleBorder(),
                child: Icon(
                  Icons.add,
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
                onPressed: () {
                  AddTaskBottomSheet.show(
                    context: context,
                    initTask: _createInitialTask(currentChecklist),
                  );
                },
              ),
      ),
    );
  }
}
