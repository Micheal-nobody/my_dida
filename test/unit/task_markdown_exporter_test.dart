import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_markdown_exporter.dart';

void main() {
  const exporter = TaskMarkdownExporter();

  test('每个任务导出为一级标题、键值元数据和原始描述，并合并为一个文档', () {
    final first = Task(
      name: '撰写\n周报',
      description: '第一行\r\n第二行',
      checklistId: 41,
      initialTime: TaskTime(
        startTime: DateTime(2026, 12, 5, 9, 30),
        endTime: DateTime(2026, 12, 6, 10, 45),
      ),
      priority: TaskPriority.high,
      tags: const ['工作', '重点'],
    )..id = 1;
    final second = Task(
      name: '无日期任务',
      priority: TaskPriority.low,
    )..id = 2;

    final markdown = exporter.format(
      [first, second],
      checklistNameOf: (id) => id == 41 ? '工作清单' : '收集箱',
      childrenOf: (_) => const [],
    );

    expect(markdown, '''# 撰写 周报
date:2026-12-05 09:30 --> 2026-12-06 10:45
priority:高优先级
tags:工作,重点
checklist:工作清单

第一行
第二行

# 无日期任务
date:
priority:低优先级
tags:
checklist:收集箱''');
  });

  test('全天日期不输出时刻，导出文件名包含时间且使用 md 扩展名', () {
    final task = Task(
      name: '全天任务',
      initialTime: TaskTime(
        startTime: DateTime(2026, 12, 5),
        endTime: DateTime(2026, 12, 7),
        isAllDay: true,
      ),
    )..id = 1;

    final markdown = exporter.format(
      [task],
      checklistNameOf: (_) => '收集箱',
      childrenOf: (_) => const [],
    );

    expect(markdown, contains('date:2026-12-05 --> 2026-12-07'));
    expect(
      exporter.fileName(DateTime(2026, 12, 5, 8, 9, 10)),
      'tasks_20261205_080910.md',
    );
  });

  test('按深度优先导出子任务，标题层级随深度递增', () {
    final root = Task(name: '父任务')..id = 1;
    final firstChild = Task(name: '第一个子任务', parentTaskId: 1)..id = 2;
    final grandchild = Task(name: '孙任务', parentTaskId: 2)..id = 3;
    final secondChild = Task(name: '第二个子任务', parentTaskId: 1)..id = 4;
    final children = {
      1: [firstChild, secondChild],
      2: [grandchild],
    };

    final markdown = exporter.format(
      [root],
      checklistNameOf: (_) => '收集箱',
      childrenOf: (task) => children[task.id] ?? const [],
    );

    expect(markdown, contains('# 父任务'));
    expect(markdown, contains('## 第一个子任务'));
    expect(markdown, contains('### 孙任务'));
    expect(markdown, contains('## 第二个子任务'));

    // 深度优先：父 → 第一个子 → 孙 → 第二个子
    final rootIndex = markdown.indexOf('# 父任务');
    final firstChildIndex = markdown.indexOf('## 第一个子任务');
    final grandchildIndex = markdown.indexOf('### 孙任务');
    final secondChildIndex = markdown.indexOf('## 第二个子任务');
    expect(rootIndex, lessThan(firstChildIndex));
    expect(firstChildIndex, lessThan(grandchildIndex));
    expect(grandchildIndex, lessThan(secondChildIndex));
  });

  test('父子任务同时选中时，子任务归入父任务树而不重复导出', () {
    final root = Task(name: '根任务')..id = 1;
    final child = Task(name: '子任务', parentTaskId: 1)..id = 2;
    final children = {
      1: [child],
    };

    final markdown = exporter.format(
      [root, child],
      checklistNameOf: (_) => '收集箱',
      childrenOf: (task) => children[task.id] ?? const [],
    );

    expect('# 根任务'.allMatches(markdown).length, 1);
    expect('## 子任务'.allMatches(markdown).length, 1);
  });
}
