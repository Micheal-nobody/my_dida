import 'package:flutter/material.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/providers/task_provider.dart';
import 'package:my_dida/features/tasks/services/task_organization_service.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';
import 'package:provider/provider.dart';

class AssociateMainTaskDialog extends StatefulWidget {
  const AssociateMainTaskDialog({required this.currentTask, super.key});

  final Task currentTask;

  @override
  State<AssociateMainTaskDialog> createState() =>
      _AssociateMainTaskDialogState();

  static void show(BuildContext context, Task task) {
    showDialog(
      context: context,
      builder: (context) => AssociateMainTaskDialog(currentTask: task),
    );
  }
}

class _AssociateMainTaskDialogState extends State<AssociateMainTaskDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<Task> _tasks = [];
  Task? _selectedTask;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadRecentTasks();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRecentTasks() async {
    setState(() {
      _isLoading = true;
    });

    final taskProvider = context.read<TaskProvider>();
    final tasks = await taskProvider.searchIncompleteTasks('');

    setState(() {
      _tasks = tasks.where((task) => task.id != widget.currentTask.id).toList();
      _isLoading = false;
    });
  }

  Future<void> _searchTasks(String query) async {
    setState(() {
      _isLoading = true;
    });

    final taskProvider = context.read<TaskProvider>();
    final tasks = await taskProvider.searchIncompleteTasks(query);

    setState(() {
      _tasks = tasks.where((task) => task.id != widget.currentTask.id).toList();
      _isLoading = false;
    });
  }

  void _selectTask(Task task) {
    setState(() {
      _selectedTask = _selectedTask?.id == task.id ? null : task;
    });
  }

  Future<void> _confirmAssociation() async {
    if (_selectedTask == null) return;

    final taskCommands = Provider.of<TaskOrganizationService>(
      context,
      listen: false,
    );
    await taskCommands.attachToParent(widget.currentTask.id, _selectedTask!.id);

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: SizedBox(
      width: MediaQuery.of(context).size.width * 0.9,
      height: MediaQuery.of(context).size.height * 0.7,
      child: Column(
        children: [
          // Header
          _buildHeader(),

          // Search Box
          _buildSearchBox(),

          // Task List
          Expanded(child: _buildTaskList()),
        ],
      ),
    ),
  );

  Widget _buildHeader() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
    ),
    child: Row(
      children: [
        // 退出按钮
        IconButton(
          icon: Icon(
            Icons.close,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),

        // 标题
        const Expanded(
          child: Text(
            '关联主任务',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),

        // 确认按钮
        IconButton(
          icon: Icon(
            Icons.check,
            color: _selectedTask != null
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          onPressed: _selectedTask != null ? _confirmAssociation : null,
        ),
      ],
    ),
  );

  Widget _buildSearchBox() => Container(
    padding: const EdgeInsets.all(16),
    child: TextField(
      controller: _searchController,
      decoration: InputDecoration(
        hintText: '搜索任务...',
        prefixIcon: const Icon(Icons.search),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
        ),
      ),
      onChanged: _searchTasks,
    ),
  );

  Widget _buildTaskList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_tasks.isEmpty) {
      return Center(
        child: Text(
          '没有找到任务',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 16,
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: _tasks.length,
      itemBuilder: (context, index) {
        final task = _tasks[index];
        final isSelected = _selectedTask?.id == task.id;
        final scheduleAnchor = TaskScheduleDomain().wallAnchor(
          TaskSchedule.fromTask(task),
        );

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outlineVariant,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: ListTile(
            leading: IconButton(
              icon: Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              onPressed: () => _selectTask(task),
            ),
            title: Text(
              task.name,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
            subtitle: scheduleAnchor != null
                ? Text(
                    _formatDateTime(scheduleAnchor),
                    style: TextStyle(
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  )
                : null,
            onTap: () => _selectTask(task),
          ),
        );
      },
    );
  }

  String _formatDateTime(DateTime dateTime) =>
      "${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}";
}
