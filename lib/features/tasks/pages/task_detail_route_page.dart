import 'package:flutter/material.dart';
import 'package:my_dida/features/tasks/pages/task_detail_page.dart';

class TaskDetailRoutePage extends StatelessWidget {
  const TaskDetailRoutePage({required this.taskId, super.key});

  final int taskId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(title: const Text('任务详情')),
      body: TaskDetailPage(taskId, useSafeArea: false),
    );
  }
}
