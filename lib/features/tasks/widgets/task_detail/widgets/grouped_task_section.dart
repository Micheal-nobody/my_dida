import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/widgets/task/dismissible_task_wrapper.dart';

class GroupedTaskSection extends StatefulWidget {
  final String groupTitle;
  final List<Task> tasks;
  final List<ChecklistRef> allChecklists;
  final ChecklistRef currentChecklist;

  /// 分组内全部任务数；分页渲染时用于展示总数，未提供时等于 [tasks] 长度。
  final int? totalCount;

  const GroupedTaskSection({
    required this.groupTitle,
    required this.tasks,
    required this.allChecklists,
    required this.currentChecklist,
    this.totalCount,
    super.key,
  });

  @override
  State<GroupedTaskSection> createState() => _GroupedTaskSectionState();
}

class _GroupedTaskSectionState extends State<GroupedTaskSection> {
  bool _isExpanded = true;

  @override
  Widget build(BuildContext context) {
    final isTrashList = widget.currentChecklist.isTrash;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
          collapsedBackgroundColor: Theme.of(
            context,
          ).colorScheme.surfaceContainerLowest,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          collapsedShape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          initiallyExpanded: true,
          onExpansionChanged: (v) => setState(() => _isExpanded = v),
          title: Text(
            widget.groupTitle,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${widget.totalCount ?? widget.tasks.length}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              AnimatedRotation(
                turns: _isExpanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 100),
                child: const Icon(Icons.expand_more, size: 24),
              ),
            ],
          ),
          children: [
            for (final entry in widget.tasks.asMap().entries)
              DismissibleTaskWrapper(
                key: ValueKey('task_row_${entry.value.id}'),
                task: entry.value,
                isFirst: entry.key == 0,
                isLast: entry.key == widget.tasks.length - 1,
                isTrashList: isTrashList,
              ),

            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
