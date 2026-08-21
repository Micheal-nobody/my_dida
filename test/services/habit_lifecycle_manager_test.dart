import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/habits/models/check_in_policy.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/models/habit_check_in_record.dart';
import 'package:my_dida/features/habits/repositories/habit_check_in_record_repository.dart';
import 'package:my_dida/features/habits/repositories/habit_repository.dart';
import 'package:my_dida/features/habits/services/habit_command_service.dart';
import 'package:my_dida/features/tasks/models/task.dart';

void main() {
  late Isar isar;
  late Directory tempDir;
  late HabitRepository habitRepository;
  late HabitCheckInRecordRepository recordRepository;
  late HabitCommandService commands;

  Habit habit(String name, CheckInContext context) => Habit(
    name: name,
    icon: 'star',
    remindTime: DateTime(2026, 8, 21, 9),
    startDate: DateTime(2026, 8, 21),
    totalCheckInCount: 0,
    longestContinuousCheckInDays: 0,
  )..checkInContext = context;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await getIt.reset();
    tempDir = await Directory.systemTemp.createTemp('habit_commands_test_');
    isar = await Isar.open(
      [ChecklistSchema, HabitSchema, TaskSchema, HabitCheckInRecordSchema],
      directory: tempDir.path,
      name: 'habit_${DateTime.now().microsecondsSinceEpoch}',
    );
    getIt.registerSingleton<Isar>(isar);
    habitRepository = HabitRepository();
    recordRepository = HabitCheckInRecordRepository();
    commands = HabitCommandService(
      habitRepository: habitRepository,
      recordRepository: recordRepository,
    );
  });

  tearDown(() async {
    await getIt.reset();
    await isar.close(deleteFromDisk: true);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('Yes/No 与 Count 策略可以持久化往返', () async {
    await commands.addHabit(
      habit('完成', YesNoCheckInContext(isCompleted: true)),
    );
    await commands.addHabit(
      habit(
        '喝水',
        CountCheckInContext(targetValue: 2000, currentValue: 500, unit: '毫升 水'),
      ),
    );

    final stored = await habitRepository.getAllHabits();
    expect(stored, hasLength(2));
    expect(stored[0].checkInContext.isCompleted, isTrue);
    final count = stored[1].checkInContext as CountCheckInContext;
    expect(count.currentValue, 500);
    expect(count.unit, '毫升 水');
  });

  test('Count 打卡使用整数增量并写入记录', () async {
    final target = habit('阅读', CountCheckInContext(targetValue: 3, unit: '页'));
    await commands.addHabit(target);

    await commands.checkIn(target, value: 2);

    final stored = await habitRepository.selectById(target.id);
    expect((stored!.checkInContext as CountCheckInContext).currentValue, 2);
    expect(stored.totalCheckInCount, 1);
    final records = await recordRepository.getRecordsByHabitId(target.id);
    expect(records.single.checkInValue, 2);
  });

  test('打卡拒绝零和负数', () async {
    final target = habit('阅读', CountCheckInContext(targetValue: 3, unit: '页'));
    await commands.addHabit(target);

    expect(() => commands.checkIn(target, value: 0), throwsException);
    expect(() => commands.checkIn(target, value: -1), throwsException);
    expect(await recordRepository.getRecordsByHabitId(target.id), isEmpty);
  });

  test('每日重置清除两类当前进度并保留累计次数', () async {
    final yesNo = habit('早起', YesNoCheckInContext(isCompleted: true))
      ..totalCheckInCount = 4;
    final count = habit(
      '喝水',
      CountCheckInContext(targetValue: 3, currentValue: 2, unit: '杯'),
    )..totalCheckInCount = 5;
    await commands.addHabit(yesNo);
    await commands.addHabit(count);

    await commands.resetTodayCheckInCounts();

    final stored = await habitRepository.getAllHabits();
    expect(stored[0].checkInContext.isCompleted, isFalse);
    expect((stored[1].checkInContext as CountCheckInContext).currentValue, 0);
    expect(stored.map((habit) => habit.totalCheckInCount), [4, 5]);
  });

  test('跳过、归档、恢复、排序和删除保持仓储一致', () async {
    final first = habit('一', YesNoCheckInContext());
    final second = habit('二', YesNoCheckInContext());
    await commands.addHabit(first);
    await commands.addHabit(second);

    await commands.skipToday(first);
    expect(
      (await habitRepository.selectById(first.id))!.isTodaySkipped,
      isTrue,
    );
    expect(
      (await recordRepository.getRecordsByHabitId(first.id)).single.isSkip,
      isTrue,
    );

    await commands.archiveHabit(first.id);
    expect((await habitRepository.selectById(first.id))!.isArchived, isTrue);
    await commands.unarchiveHabit(first.id);
    expect((await habitRepository.selectById(first.id))!.isArchived, isFalse);

    await commands.reorderHabits([second, first]);
    expect((await habitRepository.selectById(second.id))!.sortOrder, 0);
    expect((await habitRepository.selectById(first.id))!.sortOrder, 1);

    await commands.deleteHabit(first.id);
    expect(await habitRepository.selectById(first.id), isNull);
    expect(await recordRepository.getRecordsByHabitId(first.id), isEmpty);
  });
}
