import 'package:isar_community/isar.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_config.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_record_repository.dart';
import 'package:my_dida/features/pomodoro/repositories/pomodoro_repository.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_record_stats.dart';

/// 番茄钟无状态配置与 CRUD 服务：Isar PomodoroConfig 读写、预设管理、
/// 历史记录查询。不持有运行时状态，通知 UI 刷新由 Facade 负责。
class PomodoroConfigService {
  PomodoroConfigService({
    required PomodoroRecordRepository pomodoroRecordRepository,
    required PomodoroRepository pomodoroRepository,
    required Isar isar,
  }) : _recordStats = PomodoroRecordStats(pomodoroRecordRepository),
       _pomodoroRecordRepository = pomodoroRecordRepository,
       _pomodoroRepository = pomodoroRepository,
       _isar = isar {
    _initFuture = _loadAndCacheConfig();
  }

  final PomodoroRecordStats _recordStats;
  final PomodoroRecordRepository _pomodoroRecordRepository;
  final PomodoroRepository _pomodoroRepository;
  final Isar _isar;

  PomodoroConfig _config = PomodoroConfig();
  Future<void>? _initFuture;

  Future<void> get initialization async => _initFuture ?? Future<void>.value();

  /// 缓存 getter（Facade 的同步 getter 依赖）
  bool get wakelockEnabled => _config.isWakelockEnabled;
  int get immersivePageIndex => _config.immersivePageIndex;
  int get focusMinutes => _config.focusMinutes;
  int get shortBreakMinutes => _config.shortBreakMinutes;
  int get longBreakMinutes => _config.longBreakMinutes;
  int get longBreakInterval => _config.longBreakInterval;
  bool get autoCompletedTask => _config.autoCompletedTask;

  // ----- Config 持久化读写（不涉及 ticker 运行时更新）-----

  Future<void> _loadAndCacheConfig() async {
    try {
      final existing = await _isar.pomodoroConfigs.where().findFirst();
      if (existing != null) {
        _config = existing;
      } else {
        await _isar.writeTxn(() async {
          await _isar.pomodoroConfigs.put(_config);
        });
      }
    } catch (_) {
      // 忽略部分测试环境下未注册该 Schema 时的异常
    }
  }

  /// 从 Isar 读入当前配置；无记录时写入默认值并返回。
  Future<PomodoroConfig> loadConfig() async {
    try {
      final existing = await _isar.pomodoroConfigs.where().findFirst();
      if (existing != null) {
        _config = existing;
        return existing;
      }
      await _isar.writeTxn(() async {
        await _isar.pomodoroConfigs.put(_config);
      });
      return _config;
    } catch (_) {
      return _config;
    }
  }

  /// 写入 Config 字段到 Isar，返回更新后的 Config 对象。
  /// ticker 运行时设置同步由调用方（Facade）协调 Session 执行。
  Future<PomodoroConfig> updateConfig({
    int? focusMin,
    int? shortMin,
    int? longMin,
    int? interval,
    bool? autoComp,
  }) async {
    final config = await loadConfig();
    if (focusMin != null) config.focusMinutes = focusMin;
    if (shortMin != null) config.shortBreakMinutes = shortMin;
    if (longMin != null) config.longBreakMinutes = longMin;
    if (interval != null) config.longBreakInterval = interval;
    if (autoComp != null) config.autoCompletedTask = autoComp;
    await _isar.writeTxn(() async {
      await _isar.pomodoroConfigs.put(config);
    });
    _config = config;
    return config;
  }

  Future<PomodoroConfig> updateWakelockEnabled(bool enabled) async {
    final config = await loadConfig();
    config.isWakelockEnabled = enabled;
    await _isar.writeTxn(() async {
      await _isar.pomodoroConfigs.put(config);
    });
    _config = config;
    return config;
  }

  Future<PomodoroConfig> updateImmersivePageIndex(int index) async {
    final config = await loadConfig();
    config.immersivePageIndex = index;
    await _isar.writeTxn(() async {
      await _isar.pomodoroConfigs.put(config);
    });
    _config = config;
    return config;
  }

  // ----- 预设 CRUD -----

  Future<List<Pomodoro>> loadPomodoros() async {
    return await _pomodoroRepository.getAll();
  }

  Future<Pomodoro> addPomodoro(String name, int focusMinutes) async {
    final pomodoro = Pomodoro(name: name, focusMinutes: focusMinutes);
    await _pomodoroRepository.insert(pomodoro);
    return pomodoro;
  }

  Future<void> deletePomodoro(int id) async {
    await _pomodoroRepository.deleteById(id);
  }

  Future<Pomodoro?> updatePomodoro(
    int id, {
    String? name,
    int? focusMinutes,
  }) async {
    final pomodoro = await _pomodoroRepository.selectById(id);
    if (pomodoro == null) return null;
    if (name != null) pomodoro.name = name;
    if (focusMinutes != null) pomodoro.focusMinutes = focusMinutes;
    await _pomodoroRepository.update(pomodoro);
    return pomodoro;
  }

  // ----- 历史记录查询（委托 RecordStats）-----

  Future<int> getPomodoroTodayMinutes(int pomodoroId) async =>
      (await _recordStats.presetStats(pomodoroId)).todayMinutes;

  Future<PomodoroPresetStats> getPomodoroPresetStats(int pomodoroId) =>
      _recordStats.presetStats(pomodoroId);

  Future<List<PomodoroRecord>> getCompletedPomodoroRecords(int pomodoroId) =>
      _recordStats.completedRecordsForPreset(pomodoroId);

  Future<void> addRecord(PomodoroRecord record) async {
    await _pomodoroRecordRepository.insert(record);
  }

  Future<PomodoroPeriodSummary> getDaySummary(DateTime date) =>
      _recordStats.daySummary(date);

  Future<PomodoroPeriodSummary> getWeekSummary(DateTime date) =>
      _recordStats.weekSummary(date);

  Future<PomodoroPeriodSummary> getMonthSummary(DateTime date) =>
      _recordStats.monthSummary(date);

  Future<PomodoroPeriodSummary> getAllSummary() => _recordStats.allSummary();

  Future<void> deleteRecord(int id) async {
    await _pomodoroRecordRepository.deleteById(id);
  }
}
