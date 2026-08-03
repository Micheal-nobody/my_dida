import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/services/habit_lifecycle_manager.dart';

class HabitLifecycleRouter {
  HabitLifecycleRouter(this._habitLifecycleManager);

  final HabitLifecycleManager _habitLifecycleManager;

  // 添加习惯
  Future<void> addHabit(Habit habit) async {
    await _habitLifecycleManager.addHabit(habit);
  }

  // 更新习惯
  Future<void> updateHabit(Habit habit) async {
    await _habitLifecycleManager.updateHabit(habit);
  }

  // 删除习惯
  Future<void> deleteHabit(int id) async {
    await _habitLifecycleManager.deleteHabit(id);
  }

  // 打卡一次
  Future<void> checkIn(Habit habit, {double? value}) async {
    await _habitLifecycleManager.checkIn(habit, value: value);
  }

  // 跳过今天
  Future<void> skipToday(Habit habit) async {
    await _habitLifecycleManager.skipToday(habit);
  }

  // 撤销一次打卡
  Future<void> undoLastCheckIn(Habit habit) async {
    await _habitLifecycleManager.undoLastCheckIn(habit);
  }

  // 撤销所有打卡
  Future<void> undoAllCheckIns(Habit habit) async {
    await _habitLifecycleManager.undoAllCheckIns(habit);
  }

  // 归档习惯
  Future<void> archiveHabit(int id) async {
    await _habitLifecycleManager.archiveHabit(id);
  }

  // 取消归档习惯
  Future<void> unarchiveHabit(int id) async {
    await _habitLifecycleManager.unarchiveHabit(id);
  }

  // 拖拽排序习惯
  Future<void> reorderHabits(List<Habit> reorderedHabits) async {
    await _habitLifecycleManager.reorderHabits(reorderedHabits);
  }
}
