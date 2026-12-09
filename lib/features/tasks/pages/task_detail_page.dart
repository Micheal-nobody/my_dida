import 'dart:async';

import 'package:flutter/material.dart';
import 'package:my_dida/core/utils/debounce_utils.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/services/task_classification_service.dart';
import 'package:my_dida/features/tasks/services/task_content_service.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/tag_picker_dialog.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/task_description_editor.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/checkpoint_item_widget.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/sub_task_section.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/task_detail_bottom_bar.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/task_detail_header.dart';
import 'package:provider/provider.dart';

// 任务详情 BottomSheet（由 TaskCard 的 onTap 触发）
class TaskDetailPage extends StatefulWidget {
  const TaskDetailPage({
    super.key,
    required this.taskId,
    this.scrollController,
    this.draggableController,
    this.snapSizes,
  });

  final int taskId;
  final ScrollController? scrollController;
  final DraggableScrollableController? draggableController;
  final List<double>? snapSizes;

  @override
  State<StatefulWidget> createState() => _TaskDetailPageState();

  static void show(
    BuildContext context,
    Task task, {
    double initialChildSize = 0.6,
    List<double> snapSizes = const [0.6, 1.0],
  }) {
    final draggableController = DraggableScrollableController();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        controller: draggableController,
        expand: false,
        // snap 开启后，snapSizes 中的尺寸之间可切换
        initialChildSize: initialChildSize,
        minChildSize: snapSizes.first,
        snap: true,
        snapSizes: snapSizes,
        builder: (context, scrollController) {
          return Material(
            color: Theme.of(context).colorScheme.surfaceContainerLowest,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            clipBehavior: Clip.antiAlias,
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: MediaQuery.removeViewInsets(
                removeBottom: true,
                context: context,
                child: TaskDetailPage(
                  taskId: task.id,
                  scrollController: scrollController,
                  draggableController: draggableController,
                  snapSizes: snapSizes,
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(draggableController.dispose);
  }
}

class _TaskDetailPageState extends State<TaskDetailPage> {
  late TaskProvider taskProvider;
  late TaskContentService contentService;
  late TaskClassificationService classificationService;
  Task? task;
  bool _isLoadingTask = true;

  @override
  void initState() {
    super.initState();
    taskProvider = Provider.of<TaskProvider>(context, listen: false);
    contentService = Provider.of<TaskContentService>(context, listen: false);
    classificationService = Provider.of<TaskClassificationService>(
      context,
      listen: false,
    );
    taskProvider.addListener(_refreshTask);
    unawaited(_loadTask());
  }

  void _refreshTask() {
    if (!mounted || task == null) return;
    final updatedTask = taskProvider.tasks
        .where((candidate) => candidate.id == widget.taskId)
        .firstOrNull;
    if (updatedTask == null) return;
    setState(() => task = updatedTask);
  }

  Future<void> _loadTask() async {
    final loadedTask = await taskProvider.getById(widget.taskId);
    if (!mounted) return;
    setState(() {
      task = loadedTask;
      _isLoadingTask = false;
    });
  }

  late final _persistDescription = debounce<String>(500, (
    newDescription,
  ) async {
    await contentService.changeDescription(task!.id, newDescription.trim());
  });

  @override
  void dispose() {
    taskProvider.removeListener(_refreshTask);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sortedCheckpointEntries =
        (task?.checkpoints.asMap().entries.toList() ??
              <MapEntry<int, CheckPoint>>[])
          ..sort((a, b) {
            if (a.value.isDone == b.value.isDone) {
              return a.key.compareTo(b.key);
            }
            return a.value.isDone ? 1 : -1;
          });

    final RenderObjectWidget body;

    if (_isLoadingTask) {
      body = const SizedBox(
        height: 300,
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (task == null) {
      body = const SizedBox(
        height: 300,
        child: Center(child: Text('任务不存在或已删除')),
      );
    } else {
      body = Column(
        children: [
          // 上区域 (Top region) - 不支持滑动
          TaskDetailHeader(
            task: task!,
            onRename: (updated) => contentService.rename(task!.id, updated),
            draggableController: widget.draggableController,
            snapSizes: widget.snapSizes,
          ),

          // 中区域 (Middle region) - 支持上下滑动
          Expanded(
            child: SingleChildScrollView(
              controller: widget.scrollController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),

                  // 如果当前任务已关联主任务，则显示主任务标题（以及跳转按钮）
                  if (task!.parentTaskId != null)
                    FutureBuilder<Task?>(
                      future: taskProvider.getTaskByParentId(
                        task!.parentTaskId!,
                      ),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData || snapshot.data == null) {
                          return const SizedBox.shrink();
                        }

                        return Row(
                          children: [
                            TextButton(
                              child: Text('父任务: ${snapshot.data!.name} >'),
                              onPressed: () {
                                TaskDetailPage.show(
                                  context,
                                  snapshot.data!,
                                  initialChildSize: 1.0,
                                  snapSizes: const [1.0],
                                );
                              },
                            ),
                          ],
                        );
                      },
                    ),

                  // 描述（富文本）
                  TaskDescriptionEditor(
                    key: ValueKey('desc_${task!.id}'),
                    taskId: task!.id,
                    value: task!.description,
                    onSubmit: (newDesc) async {
                      await _persistDescription(newDesc);
                    },
                    onChanged: (newDesc) {
                      _persistDescription(newDesc);
                    },
                  ),

                  // 统一控制左右间距
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // CheckpointItems
                        if (task!.checkpoints.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final entry in sortedCheckpointEntries)
                                  CheckpointItemWidget(
                                    key: ValueKey(
                                      'cp_${widget.taskId}_${entry.key}_${entry.value.isDone}',
                                    ),
                                    checkpoint: entry.value,
                                    onChanged: (value) async {
                                      await contentService.updateCheckpoint(
                                        task!.id,
                                        entry.key,
                                        value,
                                      );
                                    },
                                    onDelete: () async {
                                      await contentService.removeCheckpoint(
                                        task!.id,
                                        entry.key,
                                      );
                                    },
                                    onSubmitted: (value) async {
                                      await contentService
                                          .submitCheckpointAndAppend(
                                        task!.id,
                                        entry.key,
                                        value,
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),

                        // tags 显示区域（可包含多个 tag）
                        if (task!.tags.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: task!.tags
                                  .map(
                                    (tag) => ActionChip(
                                      label: Text(
                                        tag,
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                          fontSize: 13,
                                        ),
                                      ),
                                      backgroundColor: Theme.of(
                                        context,
                                      ).colorScheme.surfaceContainerHighest,
                                      side: BorderSide.none,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      onPressed: () async {
                                        if (context.mounted) {
                                          final newTags =
                                              await TagPickerDialog.show(
                                            context,
                                            initialTags: task!.tags,
                                            allTags: taskProvider.globalTags,
                                          );
                                          if (newTags != null) {
                                            await classificationService
                                                .replaceTags(
                                              task!.id,
                                              newTags,
                                            );
                                          }
                                        }
                                      },
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),

                        // 子任务
                        SubTaskSection(
                          taskId: task!.id,
                          visibleRange: Provider.of<TaskPageProvider>(
                            context,
                            listen: false,
                          ).viewState.visibleRange,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),

          // 底部区域 (Bottom region) - 不支持滑动
          TaskDetailBottomBar(task: task!),
        ],
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      body: SafeArea(child: body),
    );
  }
}
