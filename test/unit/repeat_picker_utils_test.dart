import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/shared/widgets/datetime/repeat_picker_utils.dart';

void main() {
  test('重复选项仅包含已实现的领域规则', () {
    final options = buildRepeatOptions(DateTime(2026, 8, 20));

    expect(options, isNot(contains('每分钟')));
    expect(options, isNot(contains('每小时')));
  });

  test('每周工作日选项映射为周一至周五', () {
    final pattern = mapSelectionToRepeatPattern('每周工作日 (周一至周五)', null);

    expect(pattern.type, RepeatType.weekly);
    expect(pattern.weekdays, [1, 2, 3, 4, 5]);
  });
}
