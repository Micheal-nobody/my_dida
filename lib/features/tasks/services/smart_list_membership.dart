import 'package:my_dida/core/utils/time_utils.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_schedule.dart';
import 'package:my_dida/features/tasks/services/task_schedule_domain.dart';

/// 日期分组桶，按任务排期锚点所在日期划分。
enum TaskDateBucket {
  overdue,
  earlier,
  today,
  tomorrow,
  nextSevenDays,
  later,
  none,
}

/// 智能清单成员判定与日期分桶的唯一实现。
///
/// 全部按设备本地年月日比较，[now] 可注入以避免跨日抖动。
/// 判定结果与完成状态无关，完成状态由视图可见范围另行过滤；
/// 唯一的例外是 `dateBucketOf` 需要区分「已过期」与「更早」。
class SmartListMembership {
  const SmartListMembership._();

  static const TaskScheduleDomain _scheduleDomain = TaskScheduleDomain();

  /// 无锚点返回 [TaskDateBucket.none]；锚点早于今天时按完成状态区分过期与更早。
  static TaskDateBucket dateBucketOf(Task task, {DateTime? now}) {
    final anchor = task.scheduleAnchor;
    if (anchor == null) return TaskDateBucket.none;

    final today = _dateOnly(now ?? DateTime.now());
    final anchorDate = _dateOnly(anchor);
    if (anchorDate.isBefore(today)) {
      return task.isDone ? TaskDateBucket.earlier : TaskDateBucket.overdue;
    }

    final dayOffset = anchorDate.difference(today).inDays;
    if (dayOffset == 0) return TaskDateBucket.today;
    if (dayOffset == 1) return TaskDateBucket.tomorrow;
    if (dayOffset < 7) return TaskDateBucket.nextSevenDays;
    return TaskDateBucket.later;
  }

  /// 排期与今天重叠，或未完成且锚点早于今天（已过期任务归入今天）。
  static bool isToday(Task task, {DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());
    if (_overlaps(task, today, DateTimeUtils.endOfDay(today))) return true;
    if (task.isDone) return false;
    final anchor = task.scheduleAnchor;
    return anchor != null && _dateOnly(anchor).isBefore(today);
  }

  /// 锚点不早于今天，且排期与明天重叠。
  static bool isTomorrow(Task task, {DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());
    if (!_anchorOnOrAfter(task, today)) return false;
    final tomorrow = today.add(const Duration(days: 1));
    return _overlaps(task, tomorrow, DateTimeUtils.endOfDay(tomorrow));
  }

  /// 锚点不早于今天，且排期与 [今天, 今天+6 天] 重叠。
  static bool isNextSevenDays(Task task, {DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());
    if (!_anchorOnOrAfter(task, today)) return false;
    final end = today.add(const Duration(days: 6));
    return _overlaps(task, today, DateTimeUtils.endOfDay(end));
  }

  static bool _anchorOnOrAfter(Task task, DateTime today) {
    final anchor = task.scheduleAnchor;
    return anchor != null && !_dateOnly(anchor).isBefore(today);
  }

  static bool _overlaps(Task task, DateTime start, DateTime end) =>
      _scheduleDomain.overlapsDateRange(
        TaskSchedule.fromTask(task),
        start,
        end,
      );

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
