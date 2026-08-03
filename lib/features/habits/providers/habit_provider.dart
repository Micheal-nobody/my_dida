import 'dart:async';

import 'package:flutter/material.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/models/habit_check_in_record.dart';
import 'package:my_dida/features/habits/providers/mixin/habit_lifecycle_mixin.dart';
import 'package:my_dida/features/habits/repositories/habit_check_in_record_repository.dart';
import 'package:my_dida/features/habits/repositories/habit_repository.dart';
import 'package:my_dida/features/habits/services/habit_lifecycle_manager.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';

enum HabitStatusFilter { all, incomplete, completed }

enum HabitTimeSlotFilter { all, morning, afternoon, evening }

enum HabitFrequencyFilter { all, daily, weekly }

class HabitProvider extends HabitLifecycleRouter with ChangeNotifier {
  HabitProvider({
    required HabitRepository habitRepository,
    required HabitCheckInRecordRepository recordRepository,
    required HabitLifecycleManager habitLifecycleManager,
  }) : _recordRepository = recordRepository,
       super(habitLifecycleManager) {
    _subscription = habitRepository.watchAll().listen((habits) {
      _habits = habits;
      notifyListeners();
    });
  }

  List<Habit> _habits = [];
  final HabitCheckInRecordRepository _recordRepository;
  StreamSubscription<List<Habit>>? _subscription;

  // 过滤状态
  HabitStatusFilter _statusFilter = HabitStatusFilter.all;
  HabitTimeSlotFilter _timeFilter = HabitTimeSlotFilter.all;
  HabitFrequencyFilter _frequencyFilter = HabitFrequencyFilter.all;

  // Getters
  HabitStatusFilter get statusFilter => _statusFilter;

  HabitTimeSlotFilter get timeFilter => _timeFilter;

  HabitFrequencyFilter get frequencyFilter => _frequencyFilter;

  // 获取所有进行中的习惯（未归档），并按 sortOrder 排序
  List<Habit> get activeHabits =>
      _habits.where((h) => !h.isArchived).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  // 获取所有已归档的习惯，按 sortOrder 排序
  List<Habit> get archivedHabits =>
      _habits.where((h) => h.isArchived).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  // 获取过滤后的未归档习惯列表
  List<Habit> get habits => activeHabits.where((habit) {
    // 1. 打卡状态过滤
    if (_statusFilter == HabitStatusFilter.incomplete) {
      if (isTodayCompleted(habit) || habit.isTodaySkipped) return false;
    } else if (_statusFilter == HabitStatusFilter.completed) {
      if (!isTodayCompleted(habit)) return false;
    }

    // 2. 时段过滤
    final hour = habit.remindTime.hour;
    if (_timeFilter == HabitTimeSlotFilter.morning) {
      if (hour < 5 || hour >= 12) return false;
    } else if (_timeFilter == HabitTimeSlotFilter.afternoon) {
      if (hour < 12 || hour >= 18) return false;
    } else if (_timeFilter == HabitTimeSlotFilter.evening) {
      if (hour >= 5 && hour < 18) return false;
    }

    // 3. 频次过滤
    final isWeekly = habit.rrule.type == RepeatType.weekly;
    if (_frequencyFilter == HabitFrequencyFilter.daily && isWeekly) {
      return false;
    } else if (_frequencyFilter == HabitFrequencyFilter.weekly && !isWeekly) {
      return false;
    }

    return true;
  }).toList();

  // 设置过滤条件
  void setFilters({
    HabitStatusFilter? status,
    HabitTimeSlotFilter? time,
    HabitFrequencyFilter? frequency,
  }) {
    if (status != null) _statusFilter = status;
    if (time != null) _timeFilter = time;
    if (frequency != null) _frequencyFilter = frequency;
    notifyListeners();
  }

  // 重置过滤条件
  void resetFilters() {
    _statusFilter = HabitStatusFilter.all;
    _timeFilter = HabitTimeSlotFilter.all;
    _frequencyFilter = HabitFrequencyFilter.all;
    notifyListeners();
  }

  // 获取打卡记录
  Future<List<HabitCheckInRecord>> getRecordsForHabit(int habitId) =>
      _recordRepository.getRecordsByHabitId(habitId);

  Future<List<HabitCheckInRecord>> getAllRecords() =>
      _recordRepository.getAllRecords();

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  // 检查今日是否完成打卡
  bool isTodayCompleted(Habit habit) {
    if (habit.habitType == HabitType.yesNo) {
      return habit.currentCheckInCount >= habit.checkInCount;
    } else {
      return habit.currentValue >= (habit.targetValue ?? 1.0);
    }
  }

  // 获取今日打卡进度
  double getTodayProgress(Habit habit) {
    if (habit.habitType == HabitType.yesNo) {
      if (habit.checkInCount == 0) return 0.0;
      return habit.currentCheckInCount / habit.checkInCount;
    } else {
      final target = habit.targetValue ?? 1.0;
      if (target == 0.0) return 0.0;
      return habit.currentValue / target;
    }
  }
}
