import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/logger/logger.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/settings/providers/sidebar_config_provider.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/widgets/add_task/attribute_chips.dart';
import 'package:my_dida/features/tasks/widgets/add_task/checkpoint_list_view.dart';
import 'package:my_dida/features/tasks/widgets/add_task/tag_selector_bottom_sheet.dart';
import 'package:my_dida/features/tasks/widgets/selectors/checklist_selector.dart';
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
  late final Task? parentTask;
  late final Task task;

  bool notificationEnabled = false;
  List<int> reminderOffsets = [];
  TaskScheduleEditResult? scheduleResult;
  ChecklistVO? selectedChecklist;

  bool hasError = false;
  bool hasInitPreset = false;

  @override
  void initState() {
    super.initState();
    parentTask = widget.parentTask;
    final checklistProvider = context.read<ChecklistProvider>();

    if (widget.initTask != null) {
      hasInitPreset = true;
      textController.text = widget.initTask!.name;
      descController.text = widget.initTask!.description;
      task = widget.initTask!.copyWith(copyId: false);

      notificationEnabled = widget.initTask!.notificationEnabled;
      reminderOffsets = List.from(widget.initTask!.reminderOffsets);
      if (reminderOffsets.isEmpty &&
          widget.initTask!.reminderOffsetMinutes != null) {
        reminderOffsets.add(widget.initTask!.reminderOffsetMinutes!);
      }

      scheduleResult = TaskScheduleEditResult(
        time: widget.initTask!.time.copyWith(),
        repeat: widget.initTask!.rrule,
        notificationEnabled: widget.initTask!.notificationEnabled,
        reminderOffsets: List<int>.from(widget.initTask!.reminderOffsets),
        allDayReminders: widget.initTask!.allDayReminders
            .map((item) => item.copy())
            .toList(),
      );

      if (widget.initTask!.checklistId != null) {
        selectedChecklist =
            checklistProvider.allCheckLists
                .where((item) => item.id == widget.initTask!.checklistId)
                .firstOrNull ??
            ChecklistVO(
              id: widget.initTask!.checklistId!,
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
    super.dispose();
  }

  String getDateDisplayText() {
    if (scheduleResult == null) return '设置日期';

    final time = scheduleResult!.time;
    if (time.scheduleKind == TaskScheduleKind.unscheduled) return '设置日期';
    final prefix = time.scheduleKind == TaskScheduleKind.deadline
        ? '截止'
        : '时间段';
    final mode = switch (time.mode) {
      TaskTimeMode.fixed => '固定',
      TaskTimeMode.floating => '浮动',
      TaskTimeMode.allDay => '全天',
    };
    return '$prefix · $mode · ${time.timezone}';
  }

  Future<void> addTask(BuildContext context) async {
    final String taskName = textController.text.trim();

    if (taskName.isEmpty) {
      setState(() {
        hasError = true;
      });
      return;
    }

    final Task newTask = _buildTaskFromForm(
      taskName: taskName,
      checklistProvider: context.read<ChecklistProvider>(),
    );

    logger.i('newTask == $newTask');

    await context.read<TaskProvider>().addTask(
      newTask,
      schedule: TaskSchedule.fromTask(newTask),
    );

    if (context.mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> showDateTimePicker(BuildContext context) async {
    final defaultTimezone = await context
        .read<SidebarConfigProvider>()
        .resolveDefaultTaskTimezone();
    if (!context.mounted) return;
    final result = await TaskScheduleEditor.show(
      context,
      initialTime: scheduleResult?.time ?? TaskTime(timezone: defaultTimezone),
    );
    if (result != null) {
      setState(() {
        scheduleResult = result;
        notificationEnabled = result.notificationEnabled;
        reminderOffsets = result.reminderOffsets;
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

  ChecklistVO _resolveInitialChecklist(ChecklistProvider provider) {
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

    if (scheduleResult != null) {
      newTask
        ..rrule = scheduleResult!.repeat
        ..notificationEnabled = scheduleResult!.notificationEnabled
        ..reminderOffsets = List<int>.from(scheduleResult!.reminderOffsets)
        ..reminderOffsetMinutes = scheduleResult!.reminderOffsets.firstOrNull
        ..allDayReminders = scheduleResult!.allDayReminders
            .map((item) => item.copy())
            .toList();
    }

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
    final savedTask = await context.read<TaskProvider>().addTask(newTask);
    if (!mounted) return;
    Navigator.pop(context);
    TaskDetailPage.show(context, savedTask, initialChildSize: 1.0);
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
        padding: const EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: 16,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: textController,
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
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
                onSubmitted: (value) => addTask(context),
                onChanged: (value) {
                  if (hasError && value.isNotEmpty) {
                    setState(() {
                      hasError = false;
                    });
                  }
                },
              ),
              TextField(
                controller: descController,
                maxLines: null,
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 4),
                ),
              ),
              const SizedBox(height: 8),
              AttributeChips(
                tags: task.tags,
                onDelete: (tag) {
                  setState(() {
                    task.tags.remove(tag);
                  });
                },
              ),
              if (task.checkpoints.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  '检查点',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                CheckpointListView(
                  checkpoints: task.checkpoints,
                  setCheckpoint: (index, checkpoint) {
                    setState(() {
                      task.checkpoints[index] = checkpoint;
                    });
                  },
                  onRemove: (index) {
                    if (index == -999) {
                      return;
                    }
                    setState(() {
                      task.checkpoints.removeAt(index);
                    });
                  },
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              minimumSize: Size.zero,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: Icon(
                              Icons.calendar_today,
                              size: 18,
                              color: isScheduled
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                            ),
                            label: Text(
                              getDateDisplayText(),
                              style: TextStyle(
                                color: isScheduled
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            onPressed: () => showDateTimePicker(context),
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
                  const SizedBox(width: 8),
                  IconButton(
                    icon: Icon(
                      Icons.send,
                      color: Theme.of(context).colorScheme.primary,
                      size: 20,
                    ),
                    onPressed: () => addTask(context),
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
