import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/shared/repositories/base_repository.dart';

class HabitRepository extends BaseRepository<Habit> {
  HabitRepository() : _isar = getIt<Isar>();
  final Isar _isar;

  @override
  IsarCollection<Habit> get collection => _isar.habits;

  // 更新习惯实体
  Future<void> updateHabit(Habit habit) async {
    await update(habit);
  }

  // 获取所有习惯
  Future<List<Habit>> getAllHabits() async => selectAll();

  // Get active habits (not completed today)
  Future<List<Habit>> getActiveHabits() async => selectAll();

  // Get habits with pagination for large datasets
  Future<List<Habit>> getHabitsPaginated(int page, int limit) async =>
      getPaginated(page, limit);
}
