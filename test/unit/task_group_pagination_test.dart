import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_group.dart';

Task _task(int index) => Task(name: 'task_$index')..id = index;

TaskGroup _group(String label, List<int> ids) => TaskGroup(
  key: AllTasksGroupKey(),
  label: label,
  tasks: ids.map(_task).toList(),
);

void main() {
  group('paginateTaskGroups', () {
    test('按分组顺序放行任务且总数不超过上限', () {
      final groups = [
        _group('A', [1, 2, 3]),
        _group('B', [4, 5, 6, 7]),
        _group('C', [8, 9]),
      ];

      final paged = paginateTaskGroups(groups, 5);

      expect(paged.map((item) => item.group.label), ['A', 'B']);
      expect(paged[0].tasks.map((task) => task.id), [1, 2, 3]);
      expect(paged[0].totalTaskCount, 3);
      expect(paged[1].tasks.map((task) => task.id), [4, 5]);
      expect(paged[1].totalTaskCount, 4);
    });

    test('上限大于总数时保留全部任务与原顺序', () {
      final groups = [
        _group('A', [1, 2]),
        _group('B', [3]),
      ];

      final paged = paginateTaskGroups(groups, 20);

      expect(paged.expand((item) => item.tasks).map((task) => task.id), [
        1,
        2,
        3,
      ]);
      expect(
        paged.every((item) => item.tasks.length == item.totalTaskCount),
        isTrue,
      );
    });

    test('跳过空分组', () {
      final groups = [
        _group('A', []),
        _group('B', [1]),
      ];

      final paged = paginateTaskGroups(groups, 10);

      expect(paged.map((item) => item.group.label), ['B']);
      expect(paged.single.tasks.single.id, 1);
    });

    test('上限为 0 或负数时返回空列表', () {
      final groups = [
        _group('A', [1]),
      ];

      expect(paginateTaskGroups(groups, 0), isEmpty);
      expect(paginateTaskGroups(groups, -1), isEmpty);
    });
  });
}
