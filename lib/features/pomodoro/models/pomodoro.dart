import 'package:isar_community/isar.dart';
import 'package:my_dida/shared/models/revertible_entity.dart';

part 'pomodoro.g.dart';

@Collection()
class Pomodoro extends RevertibleEntity {
  Pomodoro({required this.name, required this.focusMinutes});

  factory Pomodoro.fromJson(Map<String, dynamic> json) {
    final pomodoro = Pomodoro(
      name: json['name'] as String,
      focusMinutes: json['focusMinutes'] as int,
    );
    if (json['id'] != null) {
      pomodoro.id = json['id'] as int;
    }
    return pomodoro;
  }

  @Index(unique: true)
  String name;

  int focusMinutes;

  @override
  String toString() =>
      'PomodoroId{id: $id, name: $name, focusMinutes: $focusMinutes}';

  @override
  Map<String, dynamic> toJson() => {
    'id': id == Isar.autoIncrement ? null : id,
    'name': name,
    'focusMinutes': focusMinutes,
  };

  @override
  String get displayName => name;
}
