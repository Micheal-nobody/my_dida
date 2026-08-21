import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/habits/models/check_in_policy.dart';

void main() {
  group('CheckInContext', () {
    test('YesNo 状态可以结构化序列化并往返', () {
      final restored = CheckInContext.fromString(
        YesNoCheckInContext(isCompleted: true).serialize(),
      );

      expect(restored, isA<YesNoCheckInContext>());
      expect(restored.isCompleted, isTrue);
      expect(restored.toProcessString(), '1/1');
    });

    test('Count 状态往返时保留包含空格的单位', () {
      final restored = CheckInContext.fromString(
        CountCheckInContext(
          targetValue: 20,
          currentValue: 7,
          unit: 'fl oz',
        ).serialize(),
      );

      expect(restored, isA<CountCheckInContext>());
      final count = restored as CountCheckInContext;
      expect(count.targetValue, 20);
      expect(count.currentValue, 7);
      expect(count.unit, 'fl oz');
    });

    test('Count 只接受正目标和正增量', () {
      expect(
        () => CountCheckInContext(targetValue: 0, unit: '次'),
        throwsArgumentError,
      );
      final context = CountCheckInContext(targetValue: 2, unit: '次');
      expect(() => context.checkIn(0), throwsArgumentError);
      expect(() => context.checkIn(-1), throwsArgumentError);
    });

    test('Count 达标、超额、进度上限与重置行为正确', () {
      final context = CountCheckInContext(targetValue: 2, unit: '次');

      context.checkIn(3);
      expect(context.isCompleted, isTrue);
      expect(context.getProgress, 1);
      expect(context.currentValue, 3);

      context.reset();
      expect(context.currentValue, 0);
      expect(context.isCompleted, isFalse);
    });

    test('非法策略字符串会抛出格式异常', () {
      expect(
        () => CheckInContext.fromString('not-json'),
        throwsFormatException,
      );
    });
  });
}
