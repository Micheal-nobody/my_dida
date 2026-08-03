import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/widgets/task/dismissible_task_wrapper.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card.dart';
import 'package:provider/provider.dart';

class KanbanView extends StatefulWidget {
  const KanbanView({
    required this.groups,
    required this.currentChecklist,
    super.key,
  });

  final List<TaskColumnGroup> groups;
  final ChecklistVO currentChecklist;

  @override
  State<KanbanView> createState() => _KanbanViewState();
}

class _KanbanViewState extends State<KanbanView>
    with SingleTickerProviderStateMixin {
  final PageController _controller = PageController();
  late TabController _tabController;
  int _page = 0;
  DateTime _lastEdgeSwitch = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _initTabController();
  }

  void _initTabController() {
    final hasGroups = widget.groups.isNotEmpty;
    final length = widget.groups.length;
    _tabController = TabController(
      length: hasGroups ? length : 1,
      vsync: this,
      initialIndex: _page.clamp(0, hasGroups ? length - 1 : 0),
    );
  }

  @override
  void didUpdateWidget(KanbanView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groups.length != widget.groups.length) {
      final oldPage = _page;
      final hasGroups = widget.groups.isNotEmpty;
      _page = _page.clamp(0, hasGroups ? widget.groups.length - 1 : 0);
      final newLength = hasGroups ? widget.groups.length : 1;
      _tabController.dispose();
      _tabController = TabController(
        length: newLength,
        vsync: this,
        initialIndex: _page,
      );
      if (oldPage != _page && _controller.hasClients) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _controller.jumpToPage(_page);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _switchAtEdge(Offset position) {
    if (DateTime.now().difference(_lastEdgeSwitch).inMilliseconds < 500) return;
    final width = MediaQuery.sizeOf(context).width;
    final next = position.dx < 36
        ? _page - 1
        : position.dx > width - 36
        ? _page + 1
        : _page;
    if (next >= 0 && next < widget.groups.length && next != _page) {
      _lastEdgeSwitch = DateTime.now();
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.groups.isEmpty) return const Center(child: Text('暂无任务'));
    final taskProvider = context.watch<TaskProvider>();
    return Column(
      children: [
        Container(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          width: double.infinity,
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: Theme.of(context).colorScheme.primary,
            unselectedLabelColor: Theme.of(
              context,
            ).colorScheme.onSurfaceVariant,
            indicatorColor: Theme.of(context).colorScheme.primary,
            labelStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.normal,
            ),
            tabs: widget.groups
                .map(
                  (group) =>
                      Tab(text: '${group.title} (${group.tasks.length})'),
                )
                .toList(),
            onTap: (index) {
              _controller.animateToPage(
                index,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
              );
            },
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.groups.length,
            onPageChanged: (value) {
              setState(() {
                _page = value;
              });
              _tabController.animateTo(value);
            },
            itemBuilder: (context, pageIndex) {
              final group = widget.groups[pageIndex];
              return DragTarget<Task>(
                onMove: (details) => _switchAtEdge(details.offset),
                onWillAcceptWithDetails: (details) =>
                    taskProvider.canDragCurrentTasks &&
                    details.data.parentTaskId == null,
                onAcceptWithDetails: (details) => taskProvider.moveTaskToGroup(
                  details.data,
                  groupTitle: group.title,
                  columnId: group.columnId,
                  targetIndex: group.tasks.length,
                ),
                builder: (context, candidates, rejected) => ListView.builder(
                  itemCount: group.tasks.length,
                  itemBuilder: (context, index) {
                    final task = group.tasks[index];

                    final card = DismissibleTaskWrapper(
                      task: task,
                      isTrashList: widget.currentChecklist.isTrash,
                      checklistName: widget.currentChecklist.name,
                      checklistColor: widget.currentChecklist.color,
                    );
                    // final card = TaskCard(
                    //   key: ValueKey('board_task_${task.id}'),
                    //   task: task,
                    //   children: taskProvider.childrenOf(task),
                    //   checklistName: widget.currentChecklist.name,
                    //   checklistColor: widget.currentChecklist.color,
                    // );
                    if (!taskProvider.canDragCurrentTasks) return card;
                    return DragTarget<Task>(
                      onMove: (details) => _switchAtEdge(details.offset),
                      onAcceptWithDetails: (details) =>
                          taskProvider.moveTaskToGroup(
                            details.data,
                            groupTitle: group.title,
                            columnId: group.columnId,
                            targetIndex: index,
                          ),
                      builder: (context, candidates, rejected) =>
                          LongPressDraggable<Task>(
                            key: ValueKey('board_drag_${task.id}'),
                            data: task,
                            feedback: Material(
                              child: SizedBox(width: 320, child: card),
                            ),
                            child: card,
                          ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
