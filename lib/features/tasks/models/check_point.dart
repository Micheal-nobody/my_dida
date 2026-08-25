import 'package:isar_community/isar.dart';

part 'check_point.g.dart';

/// 每个任务可以有多个检查点
@Embedded()
class CheckPoint {
  // Whether the checkpoint is completed

  CheckPoint({this.name = '', this.isDone = false});

  String name;
  bool isDone;

  CheckPoint copyWith({String? name, bool? isDone}) {
    return CheckPoint(name: name ?? this.name, isDone: isDone ?? this.isDone);
  }
}
