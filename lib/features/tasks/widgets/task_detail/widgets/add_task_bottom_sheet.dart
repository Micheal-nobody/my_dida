import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/services/task_creation_service.dart';
import 'package:my_dida/features/tasks/widgets/add_task/tag_selector_bottom_sheet.dart';
import 'package:my_dida/features/tasks/widgets/selectors/checklist_selector.dart';
import 'package:my_dida/features/tasks/widgets/selectors/date_time_selector.dart';
import 'package:my_dida/features/tasks/widgets/selectors/task_priority_selector.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/task_schedule_editor.dart';
import 'package:provider/provider.dart';

class AddTaskBottomSheet extends StatefulWidget {
  const AddTaskBottomSheet({super.key, this.parentTask, this.initTask});

  final Task? parentTask;
  final Task? initTask;

  @override
  State<AddTaskBottomSheet> createState() => AddTaskBottomSheetState();

  static Future<T?> show<T>({
    required BuildContext context,
    Task? parentTask,
    Task? initTask,
  }) => showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: AddTaskBottomSheet(parentTask: parentTask, initTask: initTask),
    ),
  );
}

class AddTaskBottomSheetState extends State<AddTaskBottomSheet> {
  final TextEditingController textController = TextEditingController();
  final TextEditingController descController = TextEditingController();
  final FocusNode _titleFocusNode = FocusNode();
  late final Task? parentTask;
  late final Task task;

  TaskScheduleEditResult? scheduleResult;
  ChecklistRef? selectedChecklist;

  bool hasError = false;
  bool hasInitPreset = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    parentTask = widget.parentTask;
    final checklistProvider = context.read<ChecklistProvider>();

    if (widget.initTask case final initTask?) {
      hasInitPreset = true;
      textController.text = initTask.name;
      descController.text = initTask.description;
      task = initTask.copyWith(copyId: false);

      scheduleResult = TaskScheduleEditResult(
        time: initTask.time.copyWith(),
        repeat: initTask.rrule,
        notificationEnabled: false,
      );

      if (initTask.checklistId != null) {
        selectedChecklist =
            checklistProvider.allCheckLists
                .where((item) => item.id == initTask.checklistId)
                .firstOrNull ??
            ChecklistRef(
              id: initTask.checklistId!,
              name: '',
              color: Colors.grey,
            );
      } else {
        selectedChecklist = _resolveInitialChecklist(checklistProvider);
      }
    } else {
      task = Task(name: '默认值');
      selectedChecklist = _resolveInitialChecklist(checklistProvider);
    }
  }

  @override
  void dispose() {
    textController.dispose();
    descController.dispose();
    _titleFocusNode.dispose();
    super.dispose();
  }

  Future<TaskMutationResult> _createTaskFromName(String taskName) {
    final Task newTask = _buildTaskFromForm(
      taskName: taskName,
      checklistProvider: context.read<ChecklistProvider>(),
    );
    return context.read<TaskCreationService>().create(
      newTask,
      schedule: _scheduleFromResult(),
    );
  }

  Future<void> addTask(BuildContext context) async {
    if (_isSubmitting) return;
    final String taskName = textController.text.trim();

    if (taskName.isEmpty) {
      setState(() {
        hasError = true;
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
    });
    try {
      await _createTaskFromName(taskName);
      if (context.mounted) {
        Navigator.pop(context);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  /// 回车创建后保留面板，清空输入并继承当前属性，方便连续录入。
  Future<void> _addTaskAndContinue() async {
    if (_isSubmitting) return;
    final String taskName = textController.text.trim();

    if (taskName.isEmpty) {
      setState(() {
        hasError = true;
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
    });
    try {
      await _createTaskFromName(taskName);
      if (!mounted) return;
      textController.clear();
      descController.clear();
      setState(() {
        hasError = false;
      });
      _titleFocusNode.requestFocus();
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> showDateTimePicker(BuildContext context) async {
    final result = await TaskScheduleEditor.show(
      context,
      initialTime: scheduleResult?.time,
      initialSchedule: _scheduleFromResult(),
    );
    if (result != null) {
      setState(() {
        scheduleResult = result;
      });
    }
  }

  Future<void> editTags() async {
    final allTasks = context.read<TaskProvider>().tasks;
    final allTags = allTasks.expand((t) => t.tags).toSet().toList();

    final updatedTags = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => TagSelectorBottomSheet(
        initialTags: task.tags,
        allHistoryTags: allTags,
      ),
    );
    if (updatedTags != null) {
      setState(() {
        task.tags = updatedTags;
      });
    }
  }

  ChecklistRef _resolveInitialChecklist(ChecklistProvider provider) {
    final preferredChecklist = provider.currentCheckList.isSmartList
        ? AppConstants.defaultCheckList
        : provider.currentCheckList;

    return provider.allCheckLists
            .where((item) => item.id == preferredChecklist.id)
            .firstOrNull ??
        preferredChecklist;
  }

  Task _buildTaskFromForm({
    required String taskName,
    required ChecklistProvider checklistProvider,
  }) {
    final Task newTask = Task(
      name: taskName,
      initialTime: scheduleResult?.time,
      priority: task.priority,
      tags: task.tags,
      checkpoints: task.checkpoints,
      description: descController.text.trim(),
    );

    if (scheduleResult != null) newTask.rrule = scheduleResult!.repeat;

    if (parentTask != null) {
      newTask
        ..parentTaskId = parentTask!.id
        ..checklistId = parentTask!.checklistId;
      return newTask;
    }

    final selectedChecklist =
        this.selectedChecklist ?? _resolveInitialChecklist(checklistProvider);
    newTask.checklistId = selectedChecklist.isSmartList
        ? AppConstants.defaultCheckList.id
        : selectedChecklist.id;
    return newTask;
  }

  Future<void> triggerExtendedDetail() async {
    final String taskName = textController.text.trim();
    if (taskName.isEmpty) {
      setState(() {
        hasError = true;
      });
      return;
    }
    final newTask = _buildTaskFromForm(
      taskName: taskName,
      checklistProvider: context.read<ChecklistProvider>(),
    );
    final mutation = await context.read<TaskCreationService>().create(
      newTask,
      schedule: _scheduleFromResult(),
    );
    final savedTask = await context.read<TaskProvider>().getById(
      mutation.primaryTaskId!,
    );
    if (!mounted) return;
    Navigator.pop(context);
    if (savedTask != null) {
      TaskDetailPage.show(context, savedTask, initialChildSize: 1.0);
    }
  }

  TaskSchedule? _scheduleFromResult() {
    final result = scheduleResult;
    if (result == null) return null;
    return TaskSchedule(
      time: result.time,
      repeat: result.repeat,
      notificationEnabled: result.notificationEnabled,
      reminderOffsets: result.reminderOffsets,
      allDayReminders: result.allDayReminders,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isScheduled =
        scheduleResult != null &&
        scheduleResult!.time.scheduleKind != TaskScheduleKind.unscheduled;

    double totalDragY = 0;

    return GestureDetector(
      onVerticalDragUpdate: (details) {
        totalDragY += details.primaryDelta ?? 0;
      },
      onVerticalDragEnd: (details) {
        if (totalDragY < -40 || (details.primaryVelocity ?? 0) < -300) {
          triggerExtendedDetail();
        }
        totalDragY = 0;
      },
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.48,
        ),
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // task name
              TextField(
                controller: textController,
                // 仅一行语义：Enter 仍触发创建；maxLines 为 null 让长文本视觉换行
                maxLines: null,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.done,
                focusNode: _titleFocusNode,
                autofocus: !hasInitPreset,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                decoration: InputDecoration(
                  hintText: '准备做点什么？',
                  errorText: hasError ? '请输入任务名称！' : null,
                  errorStyle: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.only(top: 4),
                ),
                // 覆盖 done 的默认失焦，避免键盘收起再弹出导致面板上下跳动
                onEditingComplete: () {},
                onSubmitted: (value) => _addTaskAndContinue(),
                onChanged: (value) {
                  if (hasError && value.isNotEmpty) {
                    setState(() {
                      hasError = false;
                    });
                  }
                },
              ),

              // description
              TextField(
                controller: descController,
                maxLines: null,
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                decoration: const InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),

              // tags
              Wrap(
                spacing: 3,
                runSpacing: 2,
                children: task.tags
                    .map(
                      (tag) => InputChip(
                        label: Text(tag, style: const TextStyle(fontSize: 11)),
                        labelPadding: EdgeInsets.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        visualDensity: VisualDensity.compact,
                        onDeleted: () => setState(() {
                          task.tags.remove(tag);
                        }),
                      ),
                    )
                    .toList(),
              ),

              // 底部 toolbar
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          DateTimeSelector(
                            isHighlight: isScheduled,
                            initialTime: scheduleResult?.time,
                            icon: Icon(
                              Icons.calendar_today,
                              size: 18,
                              color: isScheduled
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                            ),
                            onChanged: (newValue) {
                              setState(() {
                                scheduleResult = newValue;
                              });
                            },
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.label_outline,
                              size: 20,
                              color: task.tags.isNotEmpty
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                            ),
                            onPressed: editTags,
                          ),
                          if (parentTask == null)
                            ChecklistSelector(
                              value: selectedChecklist == null
                                  ? null
                                  : ChecklistSelection(
                                      checklistId: selectedChecklist!.id,
                                      columnId: task.columnId,
                                    ),
                              onChanged: (selection) {
                                final checklistProvider = context
                                    .read<ChecklistProvider>();
                                final checklist = checklistProvider
                                    .allCheckLists
                                    .firstWhere(
                                      (item) =>
                                          item.id == selection.checklistId,
                                    );
                                setState(() {
                                  selectedChecklist = checklist;
                                  task.checklistId = checklist.id;
                                  task.columnId = selection.columnId;
                                });
                              },
                            ),

                          TaskPrioritySelector(
                            value: task.priority,
                            onChanged: (priority) {
                              setState(() {
                                task.priority = priority;
                              });
                            },
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.open_in_full,
                              size: 20,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                            tooltip: '全屏编辑',
                            onPressed: triggerExtendedDetail,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 占据所有的宽度
                  const SizedBox(width: 8),
                  IconButton(
                    icon: Icon(
                      Icons.send,
                      color: Theme.of(context).colorScheme.primary,
                      size: 20,
                    ),
                    onPressed: _isSubmitting ? null : () => addTask(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
