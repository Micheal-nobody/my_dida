import 'package:isar_community/isar.dart';
import 'package:my_dida/shared/models/base_entity.dart';

part 'pomodoro_config.g.dart';

@Collection()
class PomodoroConfig extends BaseEntity {
  PomodoroConfig({
    this.isWakelockEnabled = false,
    this.immersivePageIndex = 0,
    this.focusMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
    this.longBreakInterval = 4,
    this.autoStartBreak = true,
    this.autoStartFocus = false,
    this.autoCompletedTask = false,
  }) {
    id = 1;
  }

  bool isWakelockEnabled;
  int immersivePageIndex;
  int focusMinutes;
  int shortBreakMinutes;
  int longBreakMinutes;
  int longBreakInterval;
  bool autoStartBreak;
  bool autoStartFocus;
  bool autoCompletedTask;
}
