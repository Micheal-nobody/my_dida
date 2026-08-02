import 'package:isar_community/isar.dart';
import 'package:my_dida/shared/models/revertible_entity.dart';

part 'pomodoro_record.g.dart';

@Collection()
class PomodoroRecord extends RevertibleEntity {
  PomodoroRecord({
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
    this.taskId,
    this.taskName,
    this.categoryName,
    this.pomodoroId,
    this.isCompleted = true,
  });

  factory PomodoroRecord.fromJson(Map<String, dynamic> json) {
    final record = PomodoroRecord(
      startTime: DateTime.parse(json['startTime'] as String),
      endTime: DateTime.parse(json['endTime'] as String),
      durationMinutes: json['durationMinutes'] as int,
      taskId: json['taskId'] as int?,
      taskName: json['taskName'] as String?,
      categoryName: json['categoryName'] as String?,
      pomodoroId: json['pomodoroId'] as int?,
      isCompleted: json['isCompleted'] as bool? ?? true,
    );
    if (json['id'] != null) {
      record.id = json['id'] as int;
    }
    return record;
  }

  @Index()
  int? taskId;

  @Index()
  int? pomodoroId;

  String? taskName;

  String? categoryName;

  @Index()
  DateTime startTime;

  DateTime endTime;

  int durationMinutes;

  bool isCompleted;

  @override
  String toString() =>
      'TomatoRecord{id: $id, taskId: $taskId, taskName: $taskName, categoryName: $categoryName, startTime: $startTime, endTime: $endTime, durationMinutes: $durationMinutes, isCompleted: $isCompleted}';

  @override
  Map<String, dynamic> toJson() => {
    'id': id == Isar.autoIncrement ? null : id,
    'taskId': taskId,
    'pomodoroId': pomodoroId,
    'taskName': taskName,
    'categoryName': categoryName,
    'startTime': startTime.toIso8601String(),
    'endTime': endTime.toIso8601String(),
    'durationMinutes': durationMinutes,
    'isCompleted': isCompleted,
  };

  @override
  String get displayName => '';
}
