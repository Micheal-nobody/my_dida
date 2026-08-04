import 'package:flutter/material.dart';
import 'package:my_dida/features/tasks/models/task_view_state.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:my_dida/shared/widgets/base_bottom_sheet_layout.dart';
import 'package:provider/provider.dart';

class VisibleRangeDialog extends StatelessWidget {
  const VisibleRangeDialog({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => const VisibleRangeDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final taskPageProvider = Provider.of<TaskPageProvider>(context);
    final currentRange = taskPageProvider.viewState.visibleRange;

    return BaseBottomSheetLayout(
      title: '可见范围',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(
              Icons.select_all,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text('全部显示'),
            trailing: currentRange == TaskVisibleRange.all
                ? Icon(
                    Icons.check,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : null,
            onTap: () {
              taskPageProvider.setVisibleRange(TaskVisibleRange.all);
              Navigator.pop(context);
            },
          ),
          ListTile(
            leading: Icon(
              Icons.check_box_outline_blank,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text('未完成'),
            trailing: currentRange == TaskVisibleRange.undone
                ? Icon(
                    Icons.check,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : null,
            onTap: () {
              taskPageProvider.setVisibleRange(TaskVisibleRange.undone);
              Navigator.pop(context);
            },
          ),
          ListTile(
            leading: Icon(
              Icons.check_box,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text('已完成'),
            trailing: currentRange == TaskVisibleRange.done
                ? Icon(
                    Icons.check,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : null,
            onTap: () {
              taskPageProvider.setVisibleRange(TaskVisibleRange.done);
              Navigator.pop(context);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
