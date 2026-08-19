import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/core/utils/rrule_util.dart';

void main() {
  test('日期范围结束边界不包含次日发生项', () {
    final occurrences = RRuleUtil.getOccurrencesInRange(
      DateTime(2026, 8, 19, 23, 41),
      'FREQ=DAILY',
      DateTime(2026, 8, 18),
      DateTime(2026, 8, 19),
    );

    expect(occurrences, isEmpty);
  });
}
