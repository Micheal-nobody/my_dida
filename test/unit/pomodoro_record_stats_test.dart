import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_record_repository.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_record_stats.dart';

PomodoroRecord buildRecord({
  required DateTime start,
  int minutes = 25,
  bool completed = true,
  String? category,
}) {
  return PomodoroRecord(
    startTime: start,
    endTime: start.add(Duration(minutes: minutes)),
    durationMinutes: minutes,
    categoryName: category,
    isCompleted: completed,
  );
}

void main() {
  group('PomodoroRecordStats 纯计算', () {
    test('空数据时所有统计为零', () {
      final preset = PomodoroRecordStats.presetStatsFrom(const []);
      expect(preset.focusDays, 0);
      expect(preset.todayMinutes, 0);
      expect(preset.totalMinutes, 0);
      expect(preset.completedCount, 0);

      final weekStart = DateTime(2026, 5, 11);
      final week = PomodoroRecordStats.weekStatsFrom(const [], weekStart);
      expect(week.weekStart, weekStart);
      expect(week.totalMinutes, 0);
      expect(week.dayMinutes, List<int>.filled(7, 0));
      expect(PomodoroRecordStats.weekHistoryFrom(const [], weekStart), isEmpty);
    });

    test('预设统计只包含已完成记录，专注天数为不同日期数', () {
      final now = DateTime(2026, 5, 13, 15);
      final records = [
        buildRecord(start: DateTime(2026, 5, 13, 9)),
        buildRecord(start: DateTime(2026, 5, 13, 14), minutes: 30),
        buildRecord(start: DateTime(2026, 5, 12, 10), minutes: 40),
        buildRecord(
          start: DateTime(2026, 5, 13, 11),
          minutes: 50,
          completed: false,
        ),
      ];

      final stats = PomodoroRecordStats.presetStatsFrom(records, now: now);

      expect(stats.focusDays, 2);
      expect(stats.todayMinutes, 55);
      expect(stats.totalMinutes, 95);
      expect(stats.completedCount, 3);
    });

    test('未完成记录被排除，同日多条累加，跨周正确分桶', () {
      // 2026-05-11 是周一
      final weekStart = PomodoroRecordStats.weekStartOf(DateTime(2026, 5, 13));
      expect(weekStart, DateTime(2026, 5, 11));

      final records = [
        // 上周日，应排除
        buildRecord(start: DateTime(2026, 5, 10, 23), minutes: 60),
        // 周一两条，累加
        buildRecord(start: DateTime(2026, 5, 11, 8)),
        buildRecord(start: DateTime(2026, 5, 11, 20), minutes: 35),
        // 周三未完成，应排除
        buildRecord(
          start: DateTime(2026, 5, 13, 9),
          minutes: 50,
          completed: false,
        ),
        // 周日 23:59，属于本周
        buildRecord(start: DateTime(2026, 5, 17, 23, 59), minutes: 15),
        // 下周一 00:00，不属于本周
        buildRecord(start: DateTime(2026, 5, 18), minutes: 20),
      ];

      final week = PomodoroRecordStats.weekStatsFrom(records, weekStart);

      expect(week.dayMinutes, [60, 0, 0, 0, 0, 0, 15]);
      expect(week.totalMinutes, 75);
    });

    test('历史分组按日期倒序，组内按开始时间倒序', () {
      final weekStart = DateTime(2026, 5, 11);
      final records = [
        buildRecord(start: DateTime(2026, 5, 11, 9)),
        buildRecord(start: DateTime(2026, 5, 13, 9)),
        buildRecord(start: DateTime(2026, 5, 13, 15), minutes: 30),
        buildRecord(start: DateTime(2026, 5, 11, 10), completed: false),
        buildRecord(start: DateTime(2026, 5, 12, 8)),
      ];

      final groups = PomodoroRecordStats.weekHistoryFrom(records, weekStart);

      expect(groups.map((group) => group.date).toList(), [
        DateTime(2026, 5, 13),
        DateTime(2026, 5, 12),
        DateTime(2026, 5, 11),
      ]);
      expect(groups[0].records.map((r) => r.startTime.hour).toList(), [15, 9]);
      expect(groups[2].records.length, 1);
    });

    test('分钟格式化', () {
      expect(PomodoroRecordStats.formatMinutes(0), '0m');
      expect(PomodoroRecordStats.formatMinutes(-5), '0m');
      expect(PomodoroRecordStats.formatMinutes(25), '25m');
      expect(PomodoroRecordStats.formatMinutes(277), '4h 37m');
    });
  });

  group('PomodoroRecordStats 周期汇总', () {
    late Isar isar;
    late Directory tempDir;
    late PomodoroRecordRepository repository;
    late PomodoroRecordStats stats;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await getIt.reset();

      tempDir = await Directory.systemTemp.createTemp(
        'my_dida_pomodoro_stats_test_',
      );
      isar = await Isar.open(
        [PomodoroRecordSchema],
        directory: tempDir.path,
        name: 'pomodoro_stats_test_${DateTime.now().microsecondsSinceEpoch}',
      );

      getIt
        ..registerSingleton<Isar>(isar)
        ..registerSingleton<PomodoroRecordRepository>(
          PomodoroRecordRepository(),
        );
      repository = getIt<PomodoroRecordRepository>();
      stats = PomodoroRecordStats(repository);
    });

    tearDown(() async {
      await getIt.reset();
      await isar.close(deleteFromDisk: true);
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('日汇总的完成率、时段分桶与分类占比只基于已完成记录', () async {
      final day = DateTime(2026, 5, 13);
      await repository.insertAll([
        // 09:10 完成 30 分钟，08-12 时段
        buildRecord(
          start: DateTime(2026, 5, 13, 9, 10),
          minutes: 30,
          category: '工作',
        ),
        // 20:30 完成 45 分钟，20-24 时段，无分类
        buildRecord(start: DateTime(2026, 5, 13, 20, 30), minutes: 45),
        // 未完成 25 分钟，不计入统计
        buildRecord(
          start: DateTime(2026, 5, 13, 10),
          category: '工作',
          completed: false,
        ),
        // 前一天，不计入当天
        buildRecord(start: DateTime(2026, 5, 12, 10), minutes: 60),
      ]);

      final summary = await stats.daySummary(day);

      expect(summary.records.length, 3);
      expect(summary.completedCount, 2);
      expect(summary.totalMinutes, 75);
      expect(summary.completionRate, closeTo(2 / 3, 1e-9));
      expect(summary.hourlyMinutes, [0, 0, 30, 0, 0, 45]);
      expect(summary.categories.length, 2);
      expect(summary.categories[0].name, '默认收集箱');
      expect(summary.categories[0].minutes, 45);
      expect(summary.categories[1].name, '工作');
      expect(summary.categories[1].minutes, 30);
      expect(summary.dailyBuckets.length, 1);
      expect(summary.dailyBuckets.single.date, day);
      expect(summary.dailyBuckets.single.minutes, 75);
    });

    test('周汇总与月汇总覆盖完整周期分桶', () async {
      await repository.insertAll([
        buildRecord(start: DateTime(2026, 5, 11, 9)),
        buildRecord(start: DateTime(2026, 5, 17, 23, 59), minutes: 15),
        buildRecord(start: DateTime(2026, 6, 1, 9), minutes: 30),
      ]);

      final week = await stats.weekSummary(DateTime(2026, 5, 14));
      expect(week.dailyBuckets.length, 7);
      expect(week.dailyBuckets.first.date, DateTime(2026, 5, 11));
      expect(week.dailyBuckets.last.date, DateTime(2026, 5, 17));
      expect(week.totalMinutes, 40);

      final month = await stats.monthSummary(DateTime(2026, 5, 20));
      expect(month.dailyBuckets.length, 31);
      expect(month.dailyBuckets.first.date, DateTime(2026, 5));
      expect(month.dailyBuckets.last.date, DateTime(2026, 5, 31));
      expect(month.totalMinutes, 40);
    });

    test('总览保留全部记录且不生成趋势分桶', () async {
      await repository.insertAll([
        buildRecord(start: DateTime(2026, 5, 11, 9)),
        buildRecord(
          start: DateTime(2026, 5, 12, 9),
          minutes: 20,
          completed: false,
        ),
      ]);

      final summary = await stats.allSummary();

      expect(summary.records.length, 2);
      expect(summary.completedCount, 1);
      expect(summary.totalMinutes, 25);
      expect(summary.completionRate, 0.5);
      expect(summary.dailyBuckets, isEmpty);
    });
  });
}
