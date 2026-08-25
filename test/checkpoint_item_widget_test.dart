import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card/task_checkbox.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/widgets/checkpoint_item_widget.dart';

void main() {
  testWidgets('检查项勾选通过 onChanged 返回新值且不修改输入对象', (tester) async {
    final checkpoint = CheckPoint(name: '检查项');
    CheckPoint? changed;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CheckpointItemWidget(
            checkpoint: checkpoint,
            onChanged: (value) async => changed = value,
            onDelete: () async {},
            onSubmitted: (_) async {},
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TaskCheckbox));
    await tester.pump();

    expect(changed?.isDone, isTrue);
    expect(checkpoint.isDone, isFalse);
  });

  testWidgets('检查项删除调用 onDelete', (tester) async {
    var deleted = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CheckpointItemWidget(
            checkpoint: CheckPoint(name: '检查项'),
            onChanged: (_) async {},
            onDelete: () async => deleted = true,
            onSubmitted: (_) async {},
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();

    expect(deleted, isTrue);
  });

  testWidgets('检查项 Enter 通过 onSubmitted 返回修剪后的新值', (tester) async {
    final checkpoint = CheckPoint(name: '旧内容');
    CheckPoint? submitted;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CheckpointItemWidget(
            checkpoint: checkpoint,
            onChanged: (_) async {},
            onDelete: () async {},
            onSubmitted: (value) async => submitted = value,
          ),
        ),
      ),
    );

    await tester.tap(find.text('旧内容'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '  新内容  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(submitted?.name, '新内容');
    expect(checkpoint.name, '旧内容');
  });
}
