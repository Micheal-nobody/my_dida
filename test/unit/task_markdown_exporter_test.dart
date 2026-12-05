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
    );
    final second = Task(name: '无日期任务', priority: TaskPriority.low);

    final markdown = exporter.format([
      first,
      second,
    ], checklistNameOf: (id) => id == 41 ? '工作清单' : '收集箱');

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
    );

    final markdown = exporter.format([task], checklistNameOf: (_) => '收集箱');

    expect(markdown, contains('date:2026-12-05 --> 2026-12-07'));
    expect(
      exporter.fileName(DateTime(2026, 12, 5, 8, 9, 10)),
      'tasks_20261205_080910.md',
    );
  });
}
