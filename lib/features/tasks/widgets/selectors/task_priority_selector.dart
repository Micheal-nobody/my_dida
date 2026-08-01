import 'dart:async';

import 'package:flutter/material.dart';
import 'package:my_dida/features/tasks/models/task.dart';

class TaskPrioritySelector extends StatelessWidget {
  const TaskPrioritySelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final TaskPriority value;
  final FutureOr<void> Function(TaskPriority value) onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<TaskPriority>(
      initialValue: value,
      onSelected: onChanged,
      child: Icon(Icons.flag, color: value.color, size: 20),
      itemBuilder: (context) => const [
        PopupMenuItem(value: TaskPriority.high, child: Text('🔴 高优先级')),
        PopupMenuItem(value: TaskPriority.medium, child: Text('🟠 中优先级')),
        PopupMenuItem(value: TaskPriority.low, child: Text('🔵 低优先级')),
        PopupMenuItem(value: TaskPriority.none, child: Text('⚪ 无优先级')),
      ],
    );
  }
}
