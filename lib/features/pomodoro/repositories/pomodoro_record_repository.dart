import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/shared/repositories/base_repository.dart';

class PomodoroRecordRepository extends BaseRepository<PomodoroRecord> {
  PomodoroRecordRepository() : _isar = getIt<Isar>();
  final Isar _isar;

  @override
  IsarCollection<PomodoroRecord> get collection => _isar.pomodoroRecords;

  // 获取特定时间范围内的番茄专注记录
  Future<List<PomodoroRecord>> getRecordsInPeriod(
    DateTime start,
    DateTime end,
  ) async => collection.where().filter().startTimeBetween(start, end).findAll();

  // 获取某个自定义番茄钟的全部专注记录，按开始时间倒序
  Future<List<PomodoroRecord>> getByPomodoroId(int pomodoroId) async {
    final records = await collection
        .filter()
        .pomodoroIdEqualTo(pomodoroId)
        .findAll();
    records.sort((a, b) => b.startTime.compareTo(a.startTime));
    return records;
  }
}
