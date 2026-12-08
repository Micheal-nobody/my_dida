import 'dart:async';

enum PomodoroStatus { focus, shortBreak, longBreak, idle }

abstract class PomodoroEvent {}

/// 计时滴答事件，携带当前剩余秒数
class PomodoroTickEvent extends PomodoroEvent {
  PomodoroTickEvent(this.remainingSeconds);

  final int remainingSeconds;
}

/// 专注完成事件
class PomodoroFocusCompleteEvent extends PomodoroEvent {
  PomodoroFocusCompleteEvent({
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
    this.isEarly = false,
  });

  final DateTime startTime;
  final DateTime endTime;
  final int durationMinutes;

  /// 是否为用户主动提前结束，而非倒计时自然走完
  final bool isEarly;
}

/// 休息（短休/长休）完成事件
class PomodoroBreakCompleteEvent extends PomodoroEvent {
  PomodoroBreakCompleteEvent({required this.startTime, required this.endTime});

  final DateTime startTime;
  final DateTime endTime;
}

/// 放弃专注事件
class PomodoroAbandonEvent extends PomodoroEvent {
  PomodoroAbandonEvent({
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
  });

  final DateTime startTime;
  final DateTime endTime;
  final int durationMinutes;
}

/// 状态流转事件
class PomodoroStatusChangedEvent extends PomodoroEvent {
  PomodoroStatusChangedEvent(this.oldStatus, this.newStatus);

  final PomodoroStatus oldStatus;
  final PomodoroStatus newStatus;
}

/// 纯 Dart 领域类，封装番茄钟倒计时状态机和时流规则，不依赖任何 Flutter 与 I/O 库
class PomodoroTicker {
  PomodoroTicker({
    int focusMinutes = 25,
    int shortBreakMinutes = 5,
    int longBreakMinutes = 15,
    int longBreakInterval = 4,
    bool autoCompletedTask = false,
    DateTime Function()? currentTimeProvider,
  }) : _focusMinutes = focusMinutes,
       _shortBreakMinutes = shortBreakMinutes,
       _longBreakMinutes = longBreakMinutes,
       _longBreakInterval = longBreakInterval,
       _autoCompletedTask = autoCompletedTask,
       _currentTimeProvider = currentTimeProvider ?? DateTime.now {
    _duration = _focusMinutes * 60;
    _totalDuration = _focusMinutes * 60;
  }

  final DateTime Function() _currentTimeProvider;
  final StreamController<PomodoroEvent> _eventController =
      StreamController<PomodoroEvent>.broadcast(sync: true);

  Stream<PomodoroEvent> get eventStream => _eventController.stream;

  // 状态变量
  int _duration = 25 * 60;
  int _totalDuration = 25 * 60;
  PomodoroStatus _status = PomodoroStatus.idle;
  bool _isRunning = false;
  bool _isPaused = false;
  bool _awaitingNextPhase = false;
  int _completedPomodoroCount = 0;
  DateTime? _startTime;

  // 配置属性
  int _focusMinutes;
  int _shortBreakMinutes;
  int _longBreakMinutes;
  int _longBreakInterval;
  bool _autoCompletedTask;

  // 属性暴露
  int get duration => _duration;

  int get totalDuration => _totalDuration;

  PomodoroStatus get status => _status;

  bool get isRunning => _isRunning;

  bool get isPaused => _isPaused;

  /// 当前阶段已结束，正等待用户确认后进入下一阶段
  bool get awaitingNextPhase => _awaitingNextPhase;

  int get completedPomodoroCount => _completedPomodoroCount;

  DateTime? get startTime => _startTime;

  int get focusMinutes => _focusMinutes;

  int get shortBreakMinutes => _shortBreakMinutes;

  int get longBreakMinutes => _longBreakMinutes;

  int get longBreakInterval => _longBreakInterval;

  bool get autoCompletedTask => _autoCompletedTask;

  void selectFocus() {
    if (_isRunning) return;
    _awaitingNextPhase = false;
    _updateStatus(PomodoroStatus.idle);
    _duration = _focusMinutes * 60;
    _totalDuration = _focusMinutes * 60;
  }

  void selectShortBreak() {
    if (_isRunning) return;
    _awaitingNextPhase = false;
    _updateStatus(PomodoroStatus.shortBreak);
    _duration = _shortBreakMinutes * 60;
    _totalDuration = _shortBreakMinutes * 60;
  }

  void selectLongBreak() {
    if (_isRunning) return;
    _awaitingNextPhase = false;
    _updateStatus(PomodoroStatus.longBreak);
    _duration = _longBreakMinutes * 60;
    _totalDuration = _longBreakMinutes * 60;
  }

  void start() {
    if (_isRunning) return;
    _isRunning = true;
    _isPaused = false;
    _awaitingNextPhase = false;
    _startTime = _currentTimeProvider();

    if (_status == PomodoroStatus.idle) {
      _updateStatus(PomodoroStatus.focus);
      _duration = _focusMinutes * 60;
      _totalDuration = _focusMinutes * 60;
    }
  }

  void pause() {
    if (!_isRunning || _isPaused) return;
    _isPaused = true;
  }

  void resume() {
    if (!_isRunning || !_isPaused) return;
    _isPaused = false;
  }

  void abandon() {
    final endTime = _currentTimeProvider();
    final startT = _startTime;

    if (_status == PomodoroStatus.focus && startT != null) {
      final elapsedSeconds = endTime.difference(startT).inSeconds;
      final durationMins = (elapsedSeconds / 60)
          .clamp(0.0, _focusMinutes.toDouble())
          .round();
      _eventController.add(
        PomodoroAbandonEvent(
          startTime: startT,
          endTime: endTime,
          durationMinutes: durationMins,
        ),
      );
    }
    _reset();
  }

  void skipBreak() {
    if (_status == PomodoroStatus.shortBreak ||
        _status == PomodoroStatus.longBreak) {
      _reset();
    }
  }

  /// 用户主动提前结束专注：按实际专注时长记为一次成功完成，
  /// 结束后回到准备专注状态，不进入休息阶段。
  void finishFocusEarly() {
    final startT = _startTime;
    if (_status != PomodoroStatus.focus || startT == null) return;

    final endTime = _currentTimeProvider();
    final elapsedSeconds = endTime.difference(startT).inSeconds;
    final durationMins = (elapsedSeconds / 60)
        .clamp(0.0, _focusMinutes.toDouble())
        .round();

    _eventController.add(
      PomodoroFocusCompleteEvent(
        startTime: startT,
        endTime: endTime,
        durationMinutes: durationMins,
        isEarly: true,
      ),
    );

    _completedPomodoroCount++;
    _reset();
  }

  /// 外部滴答驱动，用于时间流失
  void tick([int seconds = 1]) {
    if (!_isRunning || _isPaused) return;

    if (_duration > seconds) {
      _duration -= seconds;
      _eventController.add(PomodoroTickEvent(_duration));
    } else {
      _duration = 0;
      _eventController.add(PomodoroTickEvent(0));
      _onTimeComplete();
    }
  }

  void _onTimeComplete() {
    _isRunning = false;
    _isPaused = false;
    final endTime = _currentTimeProvider();

    if (_status == PomodoroStatus.focus) {
      final startT =
          _startTime ?? endTime.subtract(Duration(minutes: _focusMinutes));
      _eventController.add(
        PomodoroFocusCompleteEvent(
          startTime: startT,
          endTime: endTime,
          durationMinutes: _focusMinutes,
        ),
      );

      _completedPomodoroCount++;

      if (_completedPomodoroCount >= _longBreakInterval) {
        _updateStatus(PomodoroStatus.longBreak);
        _duration = _longBreakMinutes * 60;
        _totalDuration = _longBreakMinutes * 60;
        _completedPomodoroCount = 0;
      } else {
        _updateStatus(PomodoroStatus.shortBreak);
        _duration = _shortBreakMinutes * 60;
        _totalDuration = _shortBreakMinutes * 60;
      }

      // 休息时间由用户确认后再开始
      _awaitingNextPhase = true;
    } else {
      _eventController.add(
        PomodoroBreakCompleteEvent(
          startTime:
              _startTime ??
              endTime.subtract(Duration(minutes: _totalDuration ~/ 60)),
          endTime: endTime,
        ),
      );

      _updateStatus(PomodoroStatus.idle);
      _duration = _focusMinutes * 60;
      _totalDuration = _focusMinutes * 60;

      // 下一轮专注由用户确认后再开始
      _awaitingNextPhase = true;
    }
  }

  void updateSettings({
    int? focusMin,
    int? shortMin,
    int? longMin,
    int? interval,
    bool? autoComp,
  }) {
    if (focusMin != null) _focusMinutes = focusMin;
    if (shortMin != null) _shortBreakMinutes = shortMin;
    if (longMin != null) _longBreakMinutes = longMin;
    if (interval != null) _longBreakInterval = interval;
    if (autoComp != null) _autoCompletedTask = autoComp;

    final isActive = _status != PomodoroStatus.idle || _isRunning;
    if (!isActive) {
      // 保留“等待用户确认”状态，避免调整设置后确认提示消失
      final awaiting = _awaitingNextPhase;
      _reset();
      _awaitingNextPhase = awaiting;
    }
  }

  /// 冷启动恢复：直接覆写内部运行时状态，不触发任何阶段流转事件，
  /// 避免恢复时误发“完成”通知或写入记录。
  void restore({
    required PomodoroStatus status,
    required bool isRunning,
    required bool isPaused,
    required bool awaitingNextPhase,
    required int remainingSeconds,
    required int totalSeconds,
    required int completedPomodoroCount,
    required DateTime? startTime,
  }) {
    _status = status;
    _isRunning = isRunning;
    _isPaused = isPaused;
    _awaitingNextPhase = awaitingNextPhase;
    _duration = remainingSeconds < 0 ? 0 : remainingSeconds;
    _totalDuration = totalSeconds < 0 ? 0 : totalSeconds;
    _completedPomodoroCount = completedPomodoroCount;
    _startTime = startTime;
  }

  void _updateStatus(PomodoroStatus newStatus) {
    if (_status != newStatus) {
      final old = _status;
      _status = newStatus;
      _eventController.add(PomodoroStatusChangedEvent(old, newStatus));
    }
  }

  void _reset() {
    _isRunning = false;
    _isPaused = false;
    _awaitingNextPhase = false;
    _updateStatus(PomodoroStatus.idle);
    _duration = _focusMinutes * 60;
    _totalDuration = _focusMinutes * 60;
    _startTime = null;
  }

  void dispose() {
    _eventController.close();
  }
}
