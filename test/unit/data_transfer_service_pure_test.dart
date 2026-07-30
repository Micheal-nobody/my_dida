import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/data_transfer/utils/dida_csv_parser.dart';

void main() {
  group('DidaCsvParser 纯单元测试', () {
    test('parseCsv 解析测试：支持带引号、逗号、回车换行', () {
      const csvText =
          'Col1,Col2,Col3\n'
          'Val1,"Val2, with comma",Val3\n'
          '"Val4 with\nnewline","Val5 ""with quotes""",Val6';

      final rows = DidaCsvParser.parseCsv(csvText);
      expect(rows.length, equals(3));

      // 第一行
      expect(rows[0], equals(['Col1', 'Col2', 'Col3']));

      // 第二行
      expect(rows[1][0], equals('Val1'));
      expect(rows[1][1], equals('Val2, with comma'));
      expect(rows[1][2], equals('Val3'));

      // 第三行
      expect(rows[2][0], equals('Val4 with\nnewline'));
      expect(rows[2][1], equals('Val5 "with quotes"'));
      expect(rows[2][2], equals('Val6'));
    });

    test('parseDateTime 解析测试：支持时区转化与普通时间格式', () {
      final t1 = DidaCsvParser.parseDateTime('2026-07-06T16:00:00+0000');
      expect(t1, isNotNull);
      expect(t1!.isUtc, isFalse); // toLocal 之后变为本地时区

      final t2 = DidaCsvParser.parseDateTime('2026-07-06T16:00:00+0800');
      expect(t2, isNotNull);

      final t3 = DidaCsvParser.parseDateTime('');
      expect(t3, isNull);
    });

    test('parsePriority 优先级解析测试', () {
      expect(DidaCsvParser.parsePriorityIndex('0'), equals(0));
      expect(DidaCsvParser.parsePriorityIndex('1'), equals(1));
      expect(DidaCsvParser.parsePriorityIndex('3'), equals(2));
      expect(DidaCsvParser.parsePriorityIndex('5'), equals(3));
      expect(DidaCsvParser.parsePriorityIndex('invalid'), equals(0));
    });

    test('parseTags 标签解析测试', () {
      expect(DidaCsvParser.parseTags(''), equals([]));
      expect(DidaCsvParser.parseTags('标签1'), equals(['标签1']));
      expect(
        DidaCsvParser.parseTags('标签1,标签2 标签3'),
        equals(['标签1', '标签2', '标签3']),
      );
    });
  });
}
