import 'package:isar_community/isar.dart';

part 'all_day_reminder.g.dart';

@embedded
class AllDayReminder {
  AllDayReminder({this.daysBefore = 0, this.hour = 9, this.minute = 0}) {
    if (daysBefore < 0) throw ArgumentError('提前天数不能为负数');
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw ArgumentError('提醒时刻无效');
    }
  }

  int daysBefore;
  int hour;
  int minute;

  AllDayReminder copy() =>
      AllDayReminder(daysBefore: daysBefore, hour: hour, minute: minute);
}
