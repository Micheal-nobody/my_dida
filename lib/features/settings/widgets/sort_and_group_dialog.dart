import 'package:flutter/material.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:provider/provider.dart';

class SortAndGroupDialog extends StatelessWidget {
  const SortAndGroupDialog({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => const SortAndGroupDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final taskPageProvider = Provider.of<TaskPageProvider>(context);
    final checklistProvider = Provider.of<ChecklistProvider>(context);
    final physical = !checklistProvider.currentCheckList.isSmartList;
    final colorScheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: Text(
                '排序与分组',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '分组方式',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final item in ChecklistGroupMode.values)
                  if ((physical || item != ChecklistGroupMode.none) &&
                      (!physical || item != ChecklistGroupMode.checklist))
                    _buildGroupChip(
                      context,
                      taskPageProvider,
                      item,
                      item.label,
                    ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '排序方式',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final item in ChecklistSortMode.values)
                  _buildSortChip(context, taskPageProvider, item, item.label),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupChip(
    BuildContext context,
    TaskPageProvider provider,
    ChecklistGroupMode val,
    String label,
  ) {
    final isSelected = provider.viewState.groupBy == val;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: Theme.of(
        context,
      ).colorScheme.primary.withValues(alpha: 0.2),
      checkmarkColor: Theme.of(context).colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.onSurface,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (selected) {
        if (selected) {
          provider.setGroupBy(val);
        }
      },
    );
  }

  Widget _buildSortChip(
    BuildContext context,
    TaskPageProvider provider,
    ChecklistSortMode val,
    String label,
  ) {
    final isSelected = provider.viewState.sortBy == val;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: Theme.of(
        context,
      ).colorScheme.primary.withValues(alpha: 0.2),
      checkmarkColor: Theme.of(context).colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.onSurface,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (selected) {
        if (selected) {
          provider.setSortBy(val);
        }
      },
    );
  }
}
