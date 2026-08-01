import 'package:flutter/material.dart';
import 'package:my_dida/core/themes/theme_provider.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/add_task_bottom_sheet.dart';

class CheckpointListView extends StatelessWidget {
  const CheckpointListView({super.key, required this.checkpoints, required this.setCheckpoint, required this.onRemove});

  final List<CheckPoint> checkpoints;
  final void Function(int, CheckPoint) setCheckpoint;
  final Function(int) onRemove;


  @override
  Widget build(BuildContext context) {

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: checkpoints.length,
      itemBuilder: (context, index) {
        final cp = checkpoints[index];

        return Row(
          children: [
            Checkbox(
              value: cp.isDone,
              activeColor: context.theme.primary,
              onChanged: (val) {
                setCheckpoint(
                  index,
                  CheckPoint(name: cp.name, isDone: val ?? false),
                );
              },
            ),
            Expanded(
              child: TextFormField(
                initialValue: cp.name,
                decoration: const InputDecoration(
                  hintText: '步骤内容',
                  border: InputBorder.none,
                ),
                onChanged: (val) {
                  setCheckpoint(
                    index,
                    CheckPoint(name: val, isDone: cp.isDone),
                  );
                },
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.close,
                color: context.theme.unselectedLabelColor,
                size: 24,
              ),
              onPressed: () => onRemove(index),
            ),
          ],
        );
      },
    );
  }
}
