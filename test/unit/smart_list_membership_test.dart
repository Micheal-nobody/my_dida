import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/smart_list_membership.dart';

void main() {
  // 固定为 2026-06-10（周三）12:30，所有断言都注入该时间，避免跨日抖动。
  final now = DateTime(2026, 6, 10, 12, 30);

  DateTime dayAt(int dayOffset, {int hour = 9}) =>
      DateTime(2026, 6, 10 + dayOffset, hour);

  Task taskAt(int dayOffset, {bool isDone = false, int hour = 9}) => Task(
    name: '任务$dayOffset',
    initialTime: TaskTime(startTime: dayAt(dayOffset, hour: hour)),
    isDone: isDone,
  );

  Task crossDayTask() => Task(
    name: '跨天任务',
    initialTime: TaskTime(startTime: dayAt(-1), endTime: dayAt(1)),
  );

  group('isToday', () {
    test('包含今天任务与已过期的未完成任务', () {
      expect(SmartListMembership.isToday(taskAt(0), now: now), isTrue);
      expect(
        SmartListMembership.isToday(taskAt(-1), now: now),
        isTrue,
        reason: '已过期的未完成任务属于今天',
      );
    });

    test('不包含已过期的已完成任务', () {
      expect(
        SmartListMembership.isToday(taskAt(-1, isDone: true), now: now),
        isFalse,
      );
    });

    test('晚间任务仍归属当天', () {
      expect(
        SmartListMembership.isToday(taskAt(0, hour: 20), now: now),
        isTrue,
      );
    });

    test('跨天排期覆盖今天时归属今天', () {
      expect(SmartListMembership.isToday(crossDayTask(), now: now), isTrue);
    });

    test('明天及更晚、无锚点任务都不属于今天', () {
      expect(SmartListMembership.isToday(taskAt(1), now: now), isFalse);
      expect(SmartListMembership.isToday(Task(name: '无日期'), now: now), isFalse);
    });
  });

  group('isTomorrow', () {
    test('锚点在明天的任务命中，今天任务不命中', () {
      expect(SmartListMembership.isTomorrow(taskAt(1), now: now), isTrue);
      expect(SmartListMembership.isTomorrow(taskAt(0), now: now), isFalse);
    });

    test('排除已过期任务，即使排期覆盖明天', () {
      expect(SmartListMembership.isTomorrow(taskAt(-1), now: now), isFalse);
      expect(SmartListMembership.isTomorrow(crossDayTask(), now: now), isFalse);
    });

    test('无锚点任务不命中', () {
      expect(
        SmartListMembership.isTomorrow(Task(name: '无日期'), now: now),
        isFalse,
      );
    });
  });

  group('isNextSevenDays', () {
    test('今天到第 6 天命中', () {
      for (var offset = 0; offset <= 6; offset++) {
        expect(
          SmartListMembership.isNextSevenDays(taskAt(offset), now: now),
          isTrue,
          reason: '今天+$offset 天应属于最近七天',
        );
      }
    });

    test('第 7 天不命中', () {
      expect(SmartListMembership.isNextSevenDays(taskAt(7), now: now), isFalse);
    });

    test('排除已过期任务，即使排期覆盖最近七天', () {
      expect(
        SmartListMembership.isNextSevenDays(taskAt(-1), now: now),
        isFalse,
      );
      expect(
        SmartListMembership.isNextSevenDays(crossDayTask(), now: now),
        isFalse,
      );
    });

    test('无锚点任务不命中', () {
      expect(
        SmartListMembership.isNextSevenDays(Task(name: '无日期'), now: now),
        isFalse,
      );
    });
  });

  group('dateBucketOf', () {
    test('按锚点日期与完成状态分桶', () {
      expect(
        SmartListMembership.dateBucketOf(taskAt(-1), now: now),
        TaskDateBucket.overdue,
      );
      expect(
        SmartListMembership.dateBucketOf(taskAt(-1, isDone: true), now: now),
        TaskDateBucket.earlier,
      );
      expect(
        SmartListMembership.dateBucketOf(taskAt(0), now: now),
        TaskDateBucket.today,
      );
      expect(
        SmartListMembership.dateBucketOf(taskAt(1), now: now),
        TaskDateBucket.tomorrow,
      );
      expect(
        SmartListMembership.dateBucketOf(taskAt(3), now: now),
        TaskDateBucket.nextSevenDays,
      );
      expect(
        SmartListMembership.dateBucketOf(taskAt(10), now: now),
        TaskDateBucket.later,
      );
    });

    test('最近七天的边界为今天+6 天命中、今天+7 天归入稍后', () {
      expect(
        SmartListMembership.dateBucketOf(taskAt(6), now: now),
        TaskDateBucket.nextSevenDays,
      );
      expect(
        SmartListMembership.dateBucketOf(taskAt(7), now: now),
        TaskDateBucket.later,
      );
    });

    test('无锚点任务属于无日期', () {
      expect(
        SmartListMembership.dateBucketOf(Task(name: '无日期'), now: now),
        TaskDateBucket.none,
      );
    });
  });
}
