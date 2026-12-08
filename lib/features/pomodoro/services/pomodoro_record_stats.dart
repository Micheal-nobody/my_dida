import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_record_repository.dart';

/// 预设番茄钟统计视图
class PomodoroPresetStats {
  const PomodoroPresetStats({
    required this.focusDays,
    required this.todayMinutes,
    required this.totalMinutes,
    required this.completedCount,
  });

  final int focusDays;
  final int todayMinutes;
  final int totalMinutes;
  final int completedCount;
}

/// 自然周（周一到周日）统计视图
class PomodoroWeekStats {
  const PomodoroWeekStats({
    required this.weekStart,
    required this.totalMinutes,
    required this.dayMinutes,
  });

  final DateTime weekStart;
  final int totalMinutes;

  /// 长度固定为 7，按周一到周日排列，只统计已完成记录。
  final List<int> dayMinutes;
}

/// 某一天的历史记录分组
class PomodoroHistoryGroup {
  const PomodoroHistoryGroup({required this.date, required this.records});

  final DateTime date;
  final List<PomodoroRecord> records;
}

/// 分类（清单）专注分钟占比
class PomodoroCategoryShare {
  const PomodoroCategoryShare({required this.name, required this.minutes});

  final String name;
  final int minutes;
}

/// 单日专注分钟数
class PomodoroDayBucket {
  const PomodoroDayBucket({required this.date, required this.minutes});

  final DateTime date;
  final int minutes;
}

/// 周期（日/周/月/全部）汇总视图
class PomodoroPeriodSummary {
  const PomodoroPeriodSummary({
    required this.records,
    required this.completedCount,
    required this.totalMinutes,
    required this.completionRate,
    required this.hourlyMinutes,
    required this.categories,
    required this.dailyBuckets,
  });

  /// 周期内全部记录，供历史明细展示。
  final List<PomodoroRecord> records;

  /// 以下统计只基于已完成记录。
  final int completedCount;
  final int totalMinutes;
  final double completionRate;

  /// 固定 6 段，每段 4 小时。
  final List<int> hourlyMinutes;
  final List<PomodoroCategoryShare> categories;

  /// 周期内每天的分钟数；总览不展示趋势图时为空列表。
  final List<PomodoroDayBucket> dailyBuckets;
}

/// 番茄记录统计的唯一实现：所有预设/周期统计规则集中在这里。
class PomodoroRecordStats {
  PomodoroRecordStats(this._repository);

  final PomodoroRecordRepository _repository;

  /// 自然周起始日（周一 00:00）。
  static DateTime weekStartOf(DateTime date) {
    final day = _dayOf(date);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  /// 分钟格式化：0m / 25m / 4h 37m。
  static String formatMinutes(int minutes) {
    if (minutes <= 0) return '0m';
    if (minutes < 60) return '${minutes}m';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    return '${hours}h ${remaining}m';
  }

  /// 预设统计：专注天数为已完成记录的不同日期数。
  static PomodoroPresetStats presetStatsFrom(
    Iterable<PomodoroRecord> records, {
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final today = _dayOf(reference);
    final focusDates = <DateTime>{};
    var todayMinutes = 0;
    var totalMinutes = 0;
    var completedCount = 0;

    for (final record in records) {
      if (!record.isCompleted) continue;
      completedCount++;
      totalMinutes += record.durationMinutes;
      final date = _dayOf(record.startTime);
      focusDates.add(date);
      if (date == today) {
        todayMinutes += record.durationMinutes;
      }
    }

    return PomodoroPresetStats(
      focusDays: focusDates.length,
      todayMinutes: todayMinutes,
      totalMinutes: totalMinutes,
      completedCount: completedCount,
    );
  }

  /// 自然周统计：周范围 [weekStart, weekStart + 7 天)。
  static PomodoroWeekStats weekStatsFrom(
    Iterable<PomodoroRecord> records,
    DateTime weekStart,
  ) {
    final start = _dayOf(weekStart);
    final dayMinutes = _dayMinutes(records, start, 7);
    var totalMinutes = 0;
    for (final minutes in dayMinutes) {
      totalMinutes += minutes;
    }
    return PomodoroWeekStats(
      weekStart: start,
      totalMinutes: totalMinutes,
      dayMinutes: dayMinutes,
    );
  }

  /// 自然周历史：只含已完成记录，按日期倒序分组，组内按开始时间倒序。
  static List<PomodoroHistoryGroup> weekHistoryFrom(
    Iterable<PomodoroRecord> records,
    DateTime weekStart,
  ) {
    final start = _dayOf(weekStart);
    final end = start.add(const Duration(days: 7));
    final groups = <DateTime, List<PomodoroRecord>>{};

    for (final record in records) {
      if (!record.isCompleted) continue;
      final startTime = record.startTime;
      if (startTime.isBefore(start) || !startTime.isBefore(end)) continue;
      groups.putIfAbsent(_dayOf(startTime), () => []).add(record);
    }

    final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final date in dates)
        PomodoroHistoryGroup(
          date: date,
          records: groups[date]!
            ..sort((a, b) => b.startTime.compareTo(a.startTime)),
        ),
    ];
  }

  /// 某个预设的全部已完成记录，按开始时间倒序。
  Future<List<PomodoroRecord>> completedRecordsForPreset(int pomodoroId) async {
    final records = await _repository.getByPomodoroId(pomodoroId);
    return records.where((record) => record.isCompleted).toList();
  }

  Future<PomodoroPresetStats> presetStats(int pomodoroId) async =>
      presetStatsFrom(await completedRecordsForPreset(pomodoroId));

  Future<PomodoroWeekStats> presetWeekStats(
    int pomodoroId,
    DateTime weekStart,
  ) async =>
      weekStatsFrom(await completedRecordsForPreset(pomodoroId), weekStart);

  Future<List<PomodoroHistoryGroup>> presetWeekHistory(
    int pomodoroId,
    DateTime weekStart,
  ) async =>
      weekHistoryFrom(await completedRecordsForPreset(pomodoroId), weekStart);

  /// 当天 00:00:00 - 23:59:59。
  Future<PomodoroPeriodSummary> daySummary(DateTime date) async {
    final start = _dayOf(date);
    final end = DateTime(start.year, start.month, start.day, 23, 59, 59);
    final records = await _repository.getRecordsInPeriod(start, end);
    return _buildPeriodSummary(
      records,
      dailyBuckets: [
        PomodoroDayBucket(
          date: start,
          minutes: _dayMinutes(records, start, 1)[0],
        ),
      ],
    );
  }

  /// 所在自然周整周。
  Future<PomodoroPeriodSummary> weekSummary(DateTime date) async {
    final weekStart = weekStartOf(date);
    final end = weekStart.add(
      const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
    );
    final records = await _repository.getRecordsInPeriod(weekStart, end);
    final dayMinutes = _dayMinutes(records, weekStart, 7);
    return _buildPeriodSummary(
      records,
      dailyBuckets: [
        for (var i = 0; i < 7; i++)
          PomodoroDayBucket(
            date: weekStart.add(Duration(days: i)),
            minutes: dayMinutes[i],
          ),
      ],
    );
  }

  /// 所在自然月。
  Future<PomodoroPeriodSummary> monthSummary(DateTime date) async {
    final start = DateTime(date.year, date.month);
    final nextMonth = date.month == 12
        ? DateTime(date.year + 1)
        : DateTime(date.year, date.month + 1);
    final end = nextMonth.subtract(const Duration(seconds: 1));
    final records = await _repository.getRecordsInPeriod(start, end);
    final daysInMonth = nextMonth.difference(start).inDays;
    final dayMinutes = _dayMinutes(records, start, daysInMonth);
    return _buildPeriodSummary(
      records,
      dailyBuckets: [
        for (var i = 0; i < daysInMonth; i++)
          PomodoroDayBucket(
            date: start.add(Duration(days: i)),
            minutes: dayMinutes[i],
          ),
      ],
    );
  }

  /// 全部记录（总览不展示趋势图，dailyBuckets 为空）。
  Future<PomodoroPeriodSummary> allSummary() async {
    final records = await _repository.selectAll();
    return _buildPeriodSummary(records, dailyBuckets: const []);
  }

  static PomodoroPeriodSummary _buildPeriodSummary(
    List<PomodoroRecord> records, {
    required List<PomodoroDayBucket> dailyBuckets,
  }) {
    final hourlyMinutes = List<int>.filled(6, 0);
    final categoryMinutes = <String, int>{};
    var completedCount = 0;
    var totalMinutes = 0;

    for (final record in records) {
      if (!record.isCompleted) continue;
      completedCount++;
      totalMinutes += record.durationMinutes;

      final bucket = (record.startTime.hour ~/ 4).clamp(0, 5);
      hourlyMinutes[bucket] += record.durationMinutes;

      final category = record.categoryName?.trim();
      final name = (category == null || category.isEmpty) ? '默认收集箱' : category;
      categoryMinutes[name] =
          (categoryMinutes[name] ?? 0) + record.durationMinutes;
    }

    final categories =
        categoryMinutes.entries
            .map(
              (entry) =>
                  PomodoroCategoryShare(name: entry.key, minutes: entry.value),
            )
            .toList()
          ..sort((a, b) => b.minutes.compareTo(a.minutes));

    return PomodoroPeriodSummary(
      records: records,
      completedCount: completedCount,
      totalMinutes: totalMinutes,
      completionRate: records.isEmpty ? 0 : completedCount / records.length,
      hourlyMinutes: hourlyMinutes,
      categories: categories,
      dailyBuckets: dailyBuckets,
    );
  }

  /// 从起点开始按天累计已完成记录的分钟数。
  static List<int> _dayMinutes(
    Iterable<PomodoroRecord> records,
    DateTime start,
    int days,
  ) {
    final result = List<int>.filled(days, 0);
    for (final record in records) {
      if (!record.isCompleted) continue;
      final index = _dayOf(record.startTime).difference(start).inDays;
      if (index < 0 || index >= days) continue;
      result[index] += record.durationMinutes;
    }
    return result;
  }

  static DateTime _dayOf(DateTime time) =>
      DateTime(time.year, time.month, time.day);
}
