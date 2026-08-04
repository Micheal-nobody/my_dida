import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:provider/provider.dart';

class ViewChangerDialog extends StatelessWidget {
  const ViewChangerDialog({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => const ViewChangerDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final taskPageProvider = Provider.of<TaskPageProvider>(context);
    final currentMode = taskPageProvider.viewState.viewMode;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              '切换视图',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(
              Icons.list,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text('列表视图'),
            trailing: currentMode == ChecklistViewMode.list
                ? Icon(
                    Icons.check,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : null,
            onTap: () {
              taskPageProvider.setViewMode(ChecklistViewMode.list);
              if (!context.mounted) return;
              Navigator.pop(context);
            },
          ),
          ListTile(
            leading: Icon(
              Icons.dashboard,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text('看板视图'),
            trailing: currentMode == ChecklistViewMode.kanban
                ? Icon(
                    Icons.check,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : null,
            onTap: () {
              taskPageProvider.setViewMode(ChecklistViewMode.kanban);
              if (!context.mounted) return;
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
