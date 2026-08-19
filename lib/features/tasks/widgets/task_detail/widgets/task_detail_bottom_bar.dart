import 'package:flutter/material.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/services/task_classification_service.dart';
import 'package:my_dida/features/tasks/services/task_content_service.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/tag_picker_dialog.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/add_task_bottom_sheet.dart';
import 'package:provider/provider.dart';

class TaskDetailBottomBar extends StatelessWidget {
  const TaskDetailBottomBar({required this.task, super.key});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final taskProvider = context.read<TaskProvider>();
    final classificationService = Provider.of<TaskClassificationService>(
      context,
      listen: false,
    );
    final contentService = Provider.of<TaskContentService>(
      context,
      listen: false,
    );

    return Consumer<TaskProvider>(
      builder: (context, provider, child) {
        final colorScheme = Theme.of(context).colorScheme;
        // Get the updated task from the provider
        final updatedTask = provider.tasks.firstWhere(
          (t) => t.id == task.id,
          orElse: () => task,
        );

        return Container(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 10,
            bottom: MediaQuery.of(context).padding.bottom + 10,
          ),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLowest,
            border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
            boxShadow: [
              BoxShadow(
                color: colorScheme.shadow.withValues(alpha: 0.08),
                blurRadius: 6,
              ),
            ],
          ),
          child: Row(
            children: [
              // tag 创建与选择
              IconButton(
                onPressed: () async {
                  final allTags = taskProvider.globalTags;
                  if (context.mounted) {
                    final newTags = await TagPickerDialog.show(
                      context,
                      initialTags: updatedTask.tags,
                      allTags: allTags,
                    );
                    if (newTags != null) {
                      await classificationService.replaceTags(
                        updatedTask.id,
                        newTags,
                      );
                    }
                  }
                },
                icon: Icon(Icons.label_outline, color: colorScheme.primary),
                tooltip: '添加/管理标签',
              ),
              const SizedBox(width: 8),

              // 新建检查点
              IconButton(
                onPressed: () async {
                  await contentService.replaceCheckpoints(updatedTask.id, [
                    ...updatedTask.checkpoints,
                    CheckPoint(),
                  ]);
                },
                icon: Icon(Icons.checklist, color: colorScheme.primary),
                tooltip: '新建检查点',
              ),
              const SizedBox(width: 8),

              // 新建子任务
              IconButton(
                onPressed: () {
                  AddTaskBottomSheet.show(
                    context: context,
                    parentTask: updatedTask,
                  );
                },
                icon: Icon(
                  Icons.subdirectory_arrow_right,
                  color: colorScheme.primary,
                ),
                tooltip: '新建子任务',
              ),
            ],
          ),
        );
      },
    );
  }
}
