import 'package:my_dida/core/errors/exceptions.dart';
import 'package:my_dida/features/habits/models/check_in_policy.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/models/habit_check_in_record.dart';
import 'package:my_dida/features/habits/repositories/habit_check_in_record_repository.dart';
import 'package:my_dida/features/habits/repositories/habit_repository.dart';

class HabitCommandService {
  HabitCommandService({
    required this.habitRepository,
    required this.recordRepository,
  });

  final HabitRepository habitRepository;
  final HabitCheckInRecordRepository recordRepository;

  Future<List<HabitCheckInRecord>> getAllRecords() async =>
      recordRepository.getAllRecords();

  Future<void> addHabit(Habit habit) async {
    try {
      await habitRepository.insert(habit);
    } catch (e) {
      throw HabitException('Failed to add habit: $e');
    }
  }

  Future<void> updateHabit(Habit habit) async {
    try {
      final oldHabit = await habitRepository.selectById(habit.id);
      if (oldHabit == null) {
        throw HabitException('Habit not found with id: ${habit.id}');
      }

      await habitRepository.update(habit);
    } catch (e) {
      throw HabitException('Failed to update habit: $e');
    }
  }

  Future<void> deleteHabit(int id) async {
    try {
      final habit = await habitRepository.selectById(id);
      if (habit == null) {
        throw HabitException('Habit not found with id: $id');
      }

      await recordRepository.deleteRecordsByHabitId(id);
      await habitRepository.deleteById(id);
    } catch (e) {
      throw HabitException('Failed to delete habit: $e');
    }
  }

  Future<void> checkIn(Habit habit, {int value = 1}) async {
    try {
      if (value <= 0) {
        throw ArgumentError.value(value, 'value', '打卡增量必须大于 0');
      }

      // 领域逻辑：修改实体字段后持久化
      final CheckInContext checkInContext = habit.checkInContext;
      habit
        ..checkInContext = checkInContext.checkIn(value)
        ..totalCheckInCount += 1;
      await habitRepository.updateHabit(habit);

      final record = HabitCheckInRecord(
        habitId: habit.id,
        checkInTime: DateTime.now(),
        checkInValue: value.toDouble(),
      );
      await recordRepository.addRecord(record);
    } catch (e) {
      throw HabitException('Failed to check in habit: $e');
    }
  }

  Future<void> skipToday(Habit habit) async {
    try {
      habit.isTodaySkipped = true;
      await habitRepository.updateHabit(habit);

      final record = HabitCheckInRecord(
        habitId: habit.id,
        checkInTime: DateTime.now(),
        isSkip: true,
      );
      await recordRepository.addRecord(record);
    } catch (e) {
      throw HabitException('Failed to skip habit: $e');
    }
  }

  Future<void> resetTodayCheckInCounts() async {
    try {
      final habits = await habitRepository.getAllHabits();
      for (final Habit habit in habits) {
        habit
          ..checkInContext = habit.checkInContext.reset()
          ..isTodaySkipped = false;
        await habitRepository.updateHabit(habit);
      }
    } catch (e) {
      throw HabitException('Failed to reset today check in counts: $e');
    }
  }

  Future<void> archiveHabit(int id) async {
    try {
      final habit = await habitRepository.selectById(id);
      if (habit != null) {
        habit.isArchived = true;
        await habitRepository.updateHabit(habit);
      }
    } catch (e) {
      throw HabitException('Failed to archive habit: $e');
    }
  }

  Future<void> unarchiveHabit(int id) async {
    try {
      final habit = await habitRepository.selectById(id);
      if (habit != null) {
        habit.isArchived = false;
        await habitRepository.updateHabit(habit);
      }
    } catch (e) {
      throw HabitException('Failed to unarchive habit: $e');
    }
  }

  Future<void> reorderHabits(List<Habit> reorderedHabits) async {
    try {
      for (int i = 0; i < reorderedHabits.length; i++) {
        final habit = reorderedHabits[i]..sortOrder = i;
        await habitRepository.updateHabit(habit);
      }
    } catch (e) {
      throw HabitException('Failed to reorder habits: $e');
    }
  }
}
