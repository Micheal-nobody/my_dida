import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/shared/repositories/base_repository.dart';

class PomodoroRepository extends BaseRepository<Pomodoro> {
  PomodoroRepository() : _isar = getIt<Isar>();
  final Isar _isar;

  @override
  IsarCollection<Pomodoro> get collection => _isar.pomodoros;

  Future<List<Pomodoro>> getAll() async => collection.where().findAll();
}
