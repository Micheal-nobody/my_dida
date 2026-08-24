import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/habits/models/check_in_policy.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/models/habit_check_in_record.dart';
import 'package:my_dida/features/habits/providers/habit_provider.dart';
import 'package:my_dida/features/habits/repositories/habit_check_in_record_repository.dart';
import 'package:my_dida/features/habits/repositories/habit_repository.dart';
import 'package:my_dida/features/habits/services/habit_command_service.dart';
import 'package:my_dida/features/habits/widgets/add_habit_dialog.dart';
import 'package:my_dida/features/habits/widgets/edit_habit_dialog.dart';
import 'package:my_dida/features/habits/widgets/habit_check_in_dialog.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/shared/widgets/numeric_stepper.dart';
import 'package:provider/provider.dart';

class _RecordingHabitCommandService extends HabitCommandService {
  _RecordingHabitCommandService({
    required super.habitRepository,
    required super.recordRepository,
  });

  Habit? added;
  Habit? updated;

  @override
  Future<void> addHabit(Habit habit) async => added = habit;

  @override
  Future<void> updateHabit(Habit habit) async => updated = habit;
}

void main() {
  late Isar isar;
  late Directory tempDir;
  late HabitRepository habitRepository;
  late HabitCheckInRecordRepository recordRepository;
  late _RecordingHabitCommandService commands;
  late HabitProvider habitProvider;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await getIt.reset();
    getIt.registerSingleton<AppMessageService>(AppMessageService());
    tempDir = await Directory.systemTemp.createTemp('habit_dialog_test_');
    isar = await Isar.open(
      [ChecklistSchema, HabitSchema, TaskSchema, HabitCheckInRecordSchema],
      directory: tempDir.path,
      name: 'habit_dialog_${DateTime.now().microsecondsSinceEpoch}',
    );
    getIt.registerSingleton<Isar>(isar);
    habitRepository = HabitRepository();
    recordRepository = HabitCheckInRecordRepository();
    commands = _RecordingHabitCommandService(
      habitRepository: habitRepository,
      recordRepository: recordRepository,
    );
    habitProvider = HabitProvider(habitRepository: habitRepository);
  });

  tearDown(() async {
    habitProvider.dispose();
    await getIt.reset();
    await isar.close(deleteFromDisk: true);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Widget app(Widget child) => MultiProvider(
    providers: [
      ChangeNotifierProvider<HabitProvider>.value(value: habitProvider),
      Provider<HabitCommandService>.value(value: commands),
    ],
    child: MaterialApp(home: Scaffold(body: child)),
  );

  Habit habit(CheckInContext context) => Habit(
    name: '阅读',
    icon: 'star',
    remindTime: DateTime(2026, 8, 21, 9),
    startDate: DateTime(2026, 8, 21),
    totalCheckInCount: 1,
    longestContinuousCheckInDays: 0,
  )..checkInContext = context;

  Future<void> selectCount(WidgetTester tester) async {
    final dropdown = find.byType(DropdownButtonFormField<CheckInType>);
    await tester.ensureVisible(dropdown);
    await tester.pump();
    await tester.tap(dropdown);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('数值打卡').last);
    await tester.pump(const Duration(milliseconds: 500));
  }

  void useLargeSurface(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1000);
    addTearDown(tester.view.reset);
  }

  testWidgets('可以创建 Count 习惯且正整数验证阻止零目标', (tester) async {
    useLargeSurface(tester);
    await tester.pumpWidget(app(const AddHabitDialog()));
    await tester.enterText(find.widgetWithText(TextFormField, '习惯名称'), '喝水');
    await selectCount(tester);

    await tester.enterText(find.widgetWithText(TextFormField, '目标数值'), '0');
    await tester.tap(find.text('创建'));
    await tester.pump();
    expect(find.text('请输入大于 0 的整数'), findsOneWidget);
    expect(commands.added, isNull);

    await tester.enterText(find.widgetWithText(TextFormField, '目标数值'), '3');
    await tester.tap(find.text('创建'));
    await tester.pump();
    final stored = commands.added!;
    expect(stored.checkInContext, isA<CountCheckInContext>());
    expect((stored.checkInContext as CountCheckInContext).targetValue, 3);
  });

  testWidgets('编辑 Yes/No 时保留完成状态', (tester) async {
    useLargeSurface(tester);
    final completed = habit(YesNoCheckInContext(isCompleted: true));
    completed.id = 1;

    await tester.pumpWidget(app(EditHabitDialog(habit: completed)));
    await tester.tap(find.text('保存'));
    await tester.pump();
    final stored = commands.updated!;
    expect(stored.checkInContext.isCompleted, isTrue);
  });

  testWidgets('编辑 Yes/No 切换 Count 时安全重置', (tester) async {
    useLargeSurface(tester);
    final completed = habit(YesNoCheckInContext(isCompleted: true));
    completed.id = 1;
    await tester.pumpWidget(app(EditHabitDialog(habit: completed)));
    await selectCount(tester);
    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(TextFormField, '目标数值'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pump();
    final count = commands.updated!.checkInContext as CountCheckInContext;
    expect(count.targetValue, 1);
    expect(count.currentValue, 0);
  });

  testWidgets('Count 打卡默认增量为 1', (tester) async {
    useLargeSurface(tester);
    final target = habit(CountCheckInContext(targetValue: 3, unit: '次'));

    await tester.pumpWidget(app(HabitCheckInDialog(habit: target)));

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, '1');
    expect(find.byType(NumericStepper), findsOneWidget);
  });

  testWidgets('Count 打卡可使用步进按钮调整数值', (tester) async {
    useLargeSurface(tester);
    final target = habit(CountCheckInContext(targetValue: 3, unit: '次'));

    await tester.pumpWidget(app(HabitCheckInDialog(habit: target)));
    await tester.tap(find.byIcon(Icons.add_circle_outline));

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, '2');
  });

  testWidgets('Count 打卡校验错误在继续编辑时清除', (tester) async {
    useLargeSurface(tester);
    final target = habit(CountCheckInContext(targetValue: 3, unit: '次'));

    await tester.pumpWidget(app(HabitCheckInDialog(habit: target)));
    final field = find.byType(TextField);
    tester.widget<TextField>(field).controller!.text = '';
    final slideHandle = find.byWidgetPredicate(
      (widget) => widget is GestureDetector && widget.onPanUpdate != null,
    );
    await tester.drag(slideHandle, const Offset(220, 0));
    await tester.pumpAndSettle();
    expect(find.text('请输入大于 0 的整数'), findsOneWidget);

    await tester.enterText(field, '2');
    await tester.pump();
    expect(find.text('请输入大于 0 的整数'), findsNothing);
  });
}
