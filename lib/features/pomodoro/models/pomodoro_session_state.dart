import 'package:isar_community/isar.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_ticker.dart';
import 'package:my_dida/shared/models/base_entity.dart';

part 'pomodoro_session_state.g.dart';

/// 番茄钟运行时会话的瞬时快照，单例（id 固定为 1）。
///
/// 仅用于应用冷启动后恢复计时状态，不属于用户可感知的历史数据，
/// 不参与备份导入导出，会话回到彻底空闲时即被删除。
/// 与 `PomodoroStatus.idle.index` 对应；枚举 index 不是常量表达式，无法直接作默认值。
const int _idleStatusIndex = 3;

@Collection()
class PomodoroSessionState extends BaseEntity {
  PomodoroSessionState({
    this.statusIndex = _idleStatusIndex,
    this.isRunning = false,
    this.isPaused = false,
    this.awaitingNextPhase = false,
    this.remainingSeconds = 25 * 60,
    this.totalSeconds = 25 * 60,
    this.completedPomodoroCount = 0,
    this.startTime,
    this.lastTickTime,
    this.activePomodoroId,
    this.associatedTaskId,
    this.focusMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
    this.longBreakInterval = 4,
    this.autoCompletedTask = false,
  }) {
    id = 1;
  }

  int statusIndex;

  bool isRunning;

  bool isPaused;

  bool awaitingNextPhase;

  int remainingSeconds;

  int totalSeconds;

  int completedPomodoroCount;

  DateTime? startTime;

  DateTime? lastTickTime;

  int? activePomodoroId;

  int? associatedTaskId;

  int focusMinutes;

  int shortBreakMinutes;

  int longBreakMinutes;

  int longBreakInterval;

  bool autoCompletedTask;

  /// 解析为枚举（越界回退到 idle）。普通方法，不会被 Isar 持久化。
  PomodoroStatus statusValue() {
    const values = PomodoroStatus.values;
    if (statusIndex >= 0 && statusIndex < values.length) {
      return values[statusIndex];
    }
    return PomodoroStatus.idle;
  }

  /// 会话是否已彻底结束（无运行态、无暂停态、也未等待下一阶段）。
  /// 普通方法，不会被 Isar 持久化。
  bool isCleared() =>
      statusIndex == PomodoroStatus.idle.index &&
      !isRunning &&
      !isPaused &&
      !awaitingNextPhase;
}
