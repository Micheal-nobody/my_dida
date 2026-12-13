import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/icon_constants.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/habits/widgets/habit_check_in_dialog.dart';
import 'package:my_dida/features/tasks/models/task_group.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/grouped_task_section.dart';
import 'package:provider/provider.dart';

class TaskListView extends StatefulWidget {
  const TaskListView({
    required this.groups,
    required this.allChecklists,
    required this.currentChecklist,
    required this.isTodayTasks,
    required this.onSwipeRightOnBlank,
    this.habitProvider,
    this.isSelectionMode = false,
    this.paginationScopeKey,
    this.pageSize = 20,
    super.key,
  });

  final List<TaskGroup> groups;
  final List<ChecklistRef> allChecklists;
  final ChecklistRef currentChecklist;
  final bool isTodayTasks;
  final VoidCallback onSwipeRightOnBlank;
  final HabitProvider? habitProvider;

  /// 多选模式下展示全部任务，避免批量操作遗漏。
  final bool isSelectionMode;

  /// 清单与视图状态的组合标识，变化时回到第一页。
  final Object? paginationScopeKey;

  /// 每次追加的任务数量。
  final int pageSize;

  @override
  State<TaskListView> createState() => _TaskListViewState();
}

class _TaskListViewState extends State<TaskListView> {
  static const double _loadMoreThreshold = 300;

  final ScrollController _scrollController = ScrollController();
  late int _visibleTaskCount;

  @override
  void initState() {
    super.initState();
    _visibleTaskCount = widget.pageSize;
    _scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(TaskListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.paginationScopeKey != oldWidget.paginationScopeKey) {
      _visibleTaskCount = widget.pageSize;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  int get _totalTaskCount =>
      widget.groups.fold(0, (total, group) => total + group.tasks.length);

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter <= _loadMoreThreshold) {
      _loadMore();
    }
  }

  void _loadMore() {
    if (widget.isSelectionMode) return;
    if (_visibleTaskCount >= _totalTaskCount) return;
    setState(() {
      _visibleTaskCount += widget.pageSize;
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = _totalTaskCount;
    final visibleCount = widget.isSelectionMode
        ? total
        : (_visibleTaskCount < total ? _visibleTaskCount : total);
    final remaining = total - visibleCount;
    final sections = paginateTaskGroups(widget.groups, visibleCount)
        .map(
          (paged) => GroupedTaskSection(
            groupTitle: paged.group.label,
            tasks: paged.tasks,
            totalCount: paged.totalTaskCount,
            allChecklists: widget.allChecklists,
            currentChecklist: widget.currentChecklist,
          ),
        )
        .toList();
    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        if (sections.isNotEmpty) SliverList.list(children: sections),
        if (remaining > 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: TextButton(
                  onPressed: _loadMore,
                  child: Text('加载更多（剩余 $remaining 个）'),
                ),
              ),
            ),
          ),
        if (widget.isTodayTasks && widget.habitProvider != null)
          SliverToBoxAdapter(
            child: TodayHabitSection(habitProvider: widget.habitProvider!),
          ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: TaskAreaBlankSpace(
            onSwipeRight: widget.onSwipeRightOnBlank,
            child:
                sections.isEmpty &&
                    !(widget.isTodayTasks && widget.habitProvider != null)
                ? const Center(child: Text('暂无任务'))
                : null,
          ),
        ),
      ],
    );
  }
}

class TodayHabitSection extends StatelessWidget {
  const TodayHabitSection({super.key, required this.habitProvider});

  final HabitProvider habitProvider;

  @override
  Widget build(BuildContext context) {
    final habits = habitProvider.activeHabits
    ..sort((a, b) => (b.isTodayCompleted ? 1 : 0) - (a.isTodayCompleted ? 1 : 0));

    if (habits.isEmpty) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Text(
                  '今日习惯',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${habits.length}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          for (final habit in habits) _HabitRow(habit: habit),
        ],
      ),
    );
  }
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({required this.habit});

  final Habit habit;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Consumer<HabitProvider>(
      builder: (context, provider, _) {
        final latest = provider.activeHabits.firstWhere(
          (h) => h.id == habit.id,
          orElse: () => habit,
        );
        final completed = latest.isTodayCompleted;
        final skipped = latest.isTodaySkipped;
        final iconData = IconConstants.getIconByName(latest.icon) ?? Icons.star;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: (completed || skipped)
                ? null
                : () =>
                      HabitCheckInDialog.show(context: context, habit: latest),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    iconData,
                    size: 20,
                    color: completed
                        ? context.semanticColors.success
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      latest.name,
                      style: TextStyle(
                        fontSize: 14,
                        color: skipped
                            ? colorScheme.onSurfaceVariant
                            : colorScheme.onSurface,
                        fontWeight: (completed || skipped)
                            ? FontWeight.normal
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (skipped)
                    Text(
                      '已跳过',
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    )
                  else
                    Icon(
                      completed
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: completed
                          ? context.semanticColors.success
                          : colorScheme.onSurfaceVariant,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class TaskAreaBlankSpace extends StatelessWidget {
  const TaskAreaBlankSpace({required this.onSwipeRight, this.child, super.key});

  static const double _minimumSwipeVelocity = 200;

  final VoidCallback onSwipeRight;
  final Widget? child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey('task_area_blank_swipe'),
    behavior: HitTestBehavior.opaque,
    onHorizontalDragEnd: (details) {
      if ((details.primaryVelocity ?? 0) > _minimumSwipeVelocity) {
        onSwipeRight();
      }
    },
    child: child ?? const SizedBox.expand(),
  );
}
