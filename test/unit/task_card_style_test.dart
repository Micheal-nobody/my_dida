import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/constants/app_constants.dart';
import 'package:my_dida/core/themes/app_color_palette.dart';
import 'package:my_dida/core/themes/app_theme.dart';
import 'package:my_dida/core/utils/time_formatter.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_mutation_result.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_completion_service.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card.dart';
import 'package:provider/provider.dart';

class _FakeChecklistProvider extends ChangeNotifier
    implements ChecklistProvider {
  @override
  ChecklistVO getById(int? id) => AppConstants.defaultCheckList;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCompletionService implements TaskCompletionService {
  @override
  Future<TaskMutationResult> setCompleted(
    int taskId,
    bool completed, {
    int? expectedRevision,
  }) async => TaskMutationResult(primaryTaskId: taskId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<Card> pumpCard(
    WidgetTester tester, {
    required bool isFirst,
    required bool isLast,
    Task? task,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppColorPalette.orange),
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider<ChecklistProvider>.value(
              value: _FakeChecklistProvider(),
            ),
            Provider<TaskCompletionService>.value(
              value: _FakeCompletionService(),
            ),
          ],
          child: Scaffold(
            body: TaskCard(
              task: task ?? Task(name: '任务'),
              isFirst: isFirst,
              isLast: isLast,
            ),
          ),
        ),
      ),
    );
    return tester.widget<Card>(find.byType(Card));
  }

  testWidgets('任务卡取消纵向间距和独立阴影', (tester) async {
    final card = await pumpCard(tester, isFirst: false, isLast: false);

    expect(card.margin, EdgeInsets.zero);
    expect(card.elevation, 0);
  });

  testWidgets('复选框与任务标题行对齐', (tester) async {
    await pumpCard(tester, isFirst: true, isLast: true);

    final tile = tester.widget<ListTile>(find.byType(ListTile));
    expect(tile.titleAlignment, ListTileTitleAlignment.titleHeight);
    expect(tile.subtitle, isNull);
  });

  testWidgets('任务描述在标题与时间之间单行显示', (tester) async {
    await pumpCard(
      tester,
      isFirst: true,
      isLast: true,
      task: Task(name: '任务', description: '这是一段任务描述'),
    );

    final description = tester.widget<Text>(find.text('这是一段任务描述'));
    expect(description.maxLines, 1);
    expect(description.overflow, TextOverflow.ellipsis);

    final titleTop = tester.getTopLeft(find.text('任务')).dy;
    final descriptionTop = tester.getTopLeft(find.text('这是一段任务描述')).dy;
    final timeTop = tester
        .getTopLeft(find.text(TimeFormatter.formatTaskDate(null)))
        .dy;
    expect(descriptionTop, greaterThan(titleTop));
    expect(descriptionTop, lessThan(timeTop));
  });

  testWidgets('空白任务描述不显示原始内容', (tester) async {
    await pumpCard(
      tester,
      isFirst: true,
      isLast: true,
      task: Task(name: '任务', description: '   '),
    );

    expect(find.text('   '), findsNothing);
  });

  testWidgets('无描述时时间信息不应更远离卡片底部', (tester) async {
    Future<double> bottomGap(Task task) async {
      final card = await pumpCard(
        tester,
        isFirst: true,
        isLast: true,
        task: task,
      );
      final cardBottom = tester.getBottomLeft(find.byWidget(card)).dy;
      final timeBottom = tester
          .getBottomLeft(find.text(TimeFormatter.formatTaskDate(null)))
          .dy;
      return cardBottom - timeBottom;
    }

    final withoutDescriptionGap = await bottomGap(Task(name: '无描述'));
    final withDescriptionGap = await bottomGap(
      Task(name: '有描述', description: '任务描述'),
    );

    expect(withoutDescriptionGap, lessThanOrEqualTo(withDescriptionGap));
  });

  testWidgets('分组首卡仅顶部保留圆角', (tester) async {
    final card = await pumpCard(tester, isFirst: true, isLast: false);
    final shape = card.shape! as RoundedRectangleBorder;
    final borderRadius = shape.borderRadius as BorderRadius;

    expect(borderRadius.topLeft, const Radius.circular(12));
    expect(borderRadius.topRight, const Radius.circular(12));
    expect(borderRadius.bottomLeft, Radius.zero);
    expect(borderRadius.bottomRight, Radius.zero);
  });

  testWidgets('分组中间卡四角均为直角', (tester) async {
    final card = await pumpCard(tester, isFirst: false, isLast: false);
    final shape = card.shape! as RoundedRectangleBorder;

    expect(shape.borderRadius, BorderRadius.zero);
  });

  testWidgets('分组尾卡仅底部保留圆角', (tester) async {
    final card = await pumpCard(tester, isFirst: false, isLast: true);
    final shape = card.shape! as RoundedRectangleBorder;
    final borderRadius = shape.borderRadius as BorderRadius;

    expect(borderRadius.topLeft, Radius.zero);
    expect(borderRadius.topRight, Radius.zero);
    expect(borderRadius.bottomLeft, const Radius.circular(12));
    expect(borderRadius.bottomRight, const Radius.circular(12));
  });

  testWidgets('重复任务在时间区域显示重复图标', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppColorPalette.orange),
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider<ChecklistProvider>.value(
              value: _FakeChecklistProvider(),
            ),
            Provider<TaskCompletionService>.value(
              value: _FakeCompletionService(),
            ),
          ],
          child: Scaffold(
            body: TaskCard(
              task: Task(name: '重复任务', rrule: const RepeatPattern.daily()),
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.repeat_rounded), findsOneWidget);
  });

  testWidgets('固定时间任务按任务时区显示当天晚间时间', (tester) async {
    final today = DateTime.now();
    await pumpCard(
      tester,
      isFirst: true,
      isLast: true,
      task: Task(
        name: '晚间任务',
        initialTime: TaskTime(
          startTime: DateTime.utc(
            today.year,
            today.month,
            today.day,
            19,
            11,
          ).subtract(const Duration(hours: 8)),
          timezone: 'Asia/Shanghai',
        ),
      ),
    );

    expect(find.text('今天,19:11'), findsOneWidget);
  });

  testWidgets('跨 UTC 日期的固定时间任务仍显示当地当天早间时间', (tester) async {
    final today = DateTime.now();
    await pumpCard(
      tester,
      isFirst: true,
      isLast: true,
      task: Task(
        name: '早间任务',
        initialTime: TaskTime(
          startTime: DateTime.utc(
            today.year,
            today.month,
            today.day,
            7,
            11,
          ).subtract(const Duration(hours: 8)),
          timezone: 'Asia/Shanghai',
        ),
      ),
    );

    expect(find.text('今天,07:11'), findsOneWidget);
  });
}
