import 'package:isar_community/isar.dart';
import 'package:my_dida/shared/models/base_entity.dart';

part 'notification.g.dart';

enum NotificationKind { timedTask, allDayTask, snoozedTask, pomodoro }

@Collection()
class Notification extends BaseEntity {
  Notification({
    required this.kind,
    this.offsetMinutes,
    this.daysBefore,
    this.hour,
    this.minute,
    this.preferredUtcOffsetMinutes,
    this.triggerAt,
  });

  static const int maxPlatformId = 0x7fffffff;

  @Index()
  @enumerated
  NotificationKind kind;
  int? offsetMinutes;
  int? daysBefore;
  int? hour;
  int? minute;
  int? preferredUtcOffsetMinutes;
  DateTime? triggerAt;

  void validate() {
    if (id != Isar.autoIncrement && (id <= 0 || id > maxPlatformId)) {
      throw StateError('通知 ID 超出 Android 32 位正整数范围：$id');
    }
    switch (kind) {
      case NotificationKind.timedTask:
        if (offsetMinutes == null || offsetMinutes! < 0) {
          throw StateError('定时任务提醒必须提供非负分钟偏移');
        }
      case NotificationKind.allDayTask:
        if (daysBefore == null ||
            daysBefore! < 0 ||
            hour == null ||
            hour! < 0 ||
            hour! > 23 ||
            minute == null ||
            minute! < 0 ||
            minute! > 59) {
          throw StateError('全天任务提醒配置无效');
        }
      case NotificationKind.snoozedTask:
        if (triggerAt == null) throw StateError('稍后提醒必须提供触发时刻');
      case NotificationKind.pomodoro:
        break;
    }
  }

  Map<String, dynamic> toConfigurationJson() => {
    'kind': kind.name,
    'offsetMinutes': offsetMinutes,
    'daysBefore': daysBefore,
    'hour': hour,
    'minute': minute,
    'preferredUtcOffsetMinutes': preferredUtcOffsetMinutes,
  };

  factory Notification.fromConfigurationJson(Map<String, dynamic> json) =>
      Notification(
        kind: NotificationKind.values.firstWhere(
          (item) => item.name == json['kind'],
        ),
        offsetMinutes: json['offsetMinutes'] as int?,
        daysBefore: json['daysBefore'] as int?,
        hour: json['hour'] as int?,
        minute: json['minute'] as int?,
        preferredUtcOffsetMinutes: json['preferredUtcOffsetMinutes'] as int?,
      );
}
