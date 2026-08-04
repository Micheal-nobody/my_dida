enum TaskVisibleRange { all, undone, done }

enum ChecklistGroupMode {
  date,
  checklist,
  priority,
  tag,
  none;

  String get label => switch (this) {
    ChecklistGroupMode.date => '按日期',
    ChecklistGroupMode.checklist => '按清单',
    ChecklistGroupMode.priority => '按优先级',
    ChecklistGroupMode.tag => '按标签',
    ChecklistGroupMode.none => '无分组',
  };
}
