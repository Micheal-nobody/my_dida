import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_ticker.dart';
import 'package:my_dida/features/pomodoro/providers/mixin/pomodoro_engine_getter_mixin.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_engine.dart';

export 'package:my_dida/features/pomodoro/models/pomodoro_ticker.dart'
    show
        PomodoroStatus,
        PomodoroEvent,
        PomodoroTickEvent,
        PomodoroFocusCompleteEvent,
        PomodoroBreakCompleteEvent,
        PomodoroAbandonEvent,
        PomodoroStatusChangedEvent;

class PomodoroProvider extends EngineManager with ChangeNotifier {
  PomodoroProvider({
    required PomodoroEngine engine,
    bool disposeEngineOnDispose = false,
  }) : _providerEngine = engine,
       _disposeEngineOnDispose = disposeEngineOnDispose,
       super(engine) {
    _subscription = engine.stateChanges.listen((_) {
      notifyListeners();
    });
  }

  final PomodoroEngine _providerEngine;
  final bool _disposeEngineOnDispose;
  late final StreamSubscription<void> _subscription;
  bool _isDisposed = false;

  bool countUpMode = false;

  void toggleCountUpMode() {
    countUpMode = !countUpMode;
    notifyListeners();
  }

  String get statusText {
    switch (status) {
      case PomodoroStatus.focus:
        return '专注中';
      case PomodoroStatus.shortBreak:
        return '短休中';
      case PomodoroStatus.longBreak:
        return '长休中';
      case PomodoroStatus.idle:
        return '准备专注';
    }
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) {
      super.notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription.cancel();
    if (_disposeEngineOnDispose) {
      _providerEngine.dispose();
    }
    super.dispose();
  }
}
