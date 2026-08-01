import 'package:flutter/material.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:provider/provider.dart';

class TaskPrioritySelector extends StatelessWidget{
  const TaskPrioritySelector({super.key, required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {

    final taskProvider = context.read<TaskProvider>();

    return PopupMenuButton<TaskPriority>(
      initialValue: task.priority,
      onSelected: (val) async {
        await taskProvider.updatePriority(task, val);
      },
      child: Icon(
        Icons.flag,
        color: task.priority.color,
        size: 20,
      ),
      // child: Container(
      //   padding: const EdgeInsets.symmetric(
      //     horizontal: 10,
      //     vertical: 6,
      //   ),
      //   child: Icon(
      //     Icons.flag,
      //     color: task.priority.color,
      //     size: 20,
      //   ),
      // ),

      itemBuilder: (context) => const [
        PopupMenuItem(
          value: TaskPriority.high,
          child: Text('🔴 高优先级'),
        ),
        PopupMenuItem(
          value: TaskPriority.medium,
          child: Text('🟠 中优先级'),
        ),
        PopupMenuItem(
          value: TaskPriority.low,
          child: Text('🔵 低优先级'),
        ),
        PopupMenuItem(
          value: TaskPriority.none,
          child: Text('⚪ 无优先级'),
        ),
      ],
    );
  }
}