import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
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

class _KanbanViewState extends State<KanbanView> {
  final PageController _controller = PageController();
  int _page = 0;
  DateTime _lastEdgeSwitch = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void dispose() {
    _controller.dispose();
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
    final provider = context.watch<TaskProvider>();
    return Column(
      children: [
        Text(
          '${widget.groups[_page].title}  ${_page + 1}/${widget.groups.length}',
        ),
        Expanded(
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.groups.length,
            onPageChanged: (value) => setState(() => _page = value),
            itemBuilder: (context, pageIndex) {
              final group = widget.groups[pageIndex];
              return DragTarget<Task>(
                onMove: (details) => _switchAtEdge(details.offset),
                onWillAcceptWithDetails: (details) =>
                    provider.canDragCurrentTasks &&
                    details.data.parentTaskId == null,
                onAcceptWithDetails: (details) => provider.moveTaskToGroup(
                  details.data,
                  groupTitle: group.title,
                  columnId: group.columnId,
                  targetIndex: group.tasks.length,
                ),
                builder: (context, candidates, rejected) => ListView.builder(
                  itemCount: group.tasks.length,
                  itemBuilder: (context, index) {
                    final task = group.tasks[index];
                    final card = TaskCard(
                      key: ValueKey('board_task_${task.id}'),
                      task: task,
                      children: provider.childrenOf(task),
                      checklistName: widget.currentChecklist.name,
                      checklistColor: widget.currentChecklist.color,
                      onToggleDone: (value) =>
                          provider.updateTaskIsDone(task, value ?? false),
                      onTap: () => TaskDetailPage.show(context, task),
                    );
                    if (!provider.canDragCurrentTasks) return card;
                    return DragTarget<Task>(
                      onMove: (details) => _switchAtEdge(details.offset),
                      onAcceptWithDetails: (details) =>
                          provider.moveTaskToGroup(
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
