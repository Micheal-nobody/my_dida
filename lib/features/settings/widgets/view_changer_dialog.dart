import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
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
    final provider = Provider.of<ChecklistProvider>(context);
    final checklist = provider.currentCheckList;
    final currentMode = checklist.viewMode;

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
            leading: const Icon(Icons.list, color: Colors.orange),
            title: const Text('列表视图'),
            trailing: currentMode == ChecklistViewMode.list
                ? const Icon(Icons.check, color: Colors.orange)
                : null,
            onTap: () async {
              await provider.updateChecklistSettings(
                checklist.id,
                viewMode: ChecklistViewMode.list,
              );
              if (!context.mounted) return;
              Navigator.pop(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.dashboard, color: Colors.orange),
            title: const Text('看板视图'),
            trailing: currentMode == ChecklistViewMode.kanban
                ? const Icon(Icons.check, color: Colors.orange)
                : null,
            onTap: () async {
              await provider.updateChecklistSettings(
                checklist.id,
                viewMode: ChecklistViewMode.kanban,
              );
              if (!context.mounted) return;
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
