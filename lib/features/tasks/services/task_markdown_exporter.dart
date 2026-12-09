import 'package:my_dida/features/tasks/models/task.dart';

class TaskMarkdownExporter {
  const TaskMarkdownExporter();

  /// 导出所选任务及其全部子任务。
  ///
  /// - 导出范围：[tasks] 及其通过 [childrenOf] 可到达的所有后代任务。
  /// - 导出顺序：对每棵任务树做深度优先遍历。
  /// - 标题层级：根任务为一级标题，每深入一层标题级数加一。
  ///
  /// 当父子任务同时被选中时，子任务不会再作为独立根重复导出，而是归入其父任务树下。
  String format(
    Iterable<Task> tasks, {
    required String Function(int? checklistId) checklistNameOf,
    required List<Task> Function(Task task) childrenOf,
  }) {
    final selected = tasks.toList(growable: false);
    final includedIds = _collectIncludedIds(selected, childrenOf);
    final roots = selected
        .where(
          (task) {
            final parentId = task.parentTaskId;
            return parentId == null || !includedIds.contains(parentId);
          },
        )
        .toList(growable: false);

    final buffer = StringBuffer();
    final visited = <int>{};
    for (var i = 0; i < roots.length; i++) {
      if (i > 0) buffer.write('\n\n');
      _formatTree(
        roots[i],
        depth: 1,
        buffer: buffer,
        checklistNameOf: checklistNameOf,
        childrenOf: childrenOf,
        visited: visited,
      );
    }
    return buffer.toString();
  }

  String fileName(DateTime now) {
    final date = _twoDigits(now.month);
    final day = _twoDigits(now.day);
    final hour = _twoDigits(now.hour);
    final minute = _twoDigits(now.minute);
    final second = _twoDigits(now.second);
    return 'tasks_${now.year}$date${day}_$hour$minute$second.md';
  }

  Set<int> _collectIncludedIds(
    List<Task> selected,
    List<Task> Function(Task) childrenOf,
  ) {
    final visited = <int>{};
    void walk(Task task) {
      if (!visited.add(task.id)) return;
      for (final child in childrenOf(task)) {
        walk(child);
      }
    }
    for (final task in selected) {
      walk(task);
    }
    return visited;
  }

  void _formatTree(
    Task task, {
    required int depth,
    required StringBuffer buffer,
    required String Function(int? checklistId) checklistNameOf,
    required List<Task> Function(Task) childrenOf,
    required Set<int> visited,
  }) {
    if (!visited.add(task.id)) return;
    buffer.write(
      _formatTask(
        task,
        depth: depth,
        checklistNameOf: checklistNameOf,
      ),
    );
    final children = childrenOf(task);
    for (var i = 0; i < children.length; i++) {
      buffer.write('\n\n');
      _formatTree(
        children[i],
        depth: depth + 1,
        buffer: buffer,
        checklistNameOf: checklistNameOf,
        childrenOf: childrenOf,
        visited: visited,
      );
    }
  }

  String _formatTask(
    Task task, {
    required int depth,
    required String Function(int? checklistId) checklistNameOf,
  }) {
    final heading = '#' * depth;
    final buffer = StringBuffer()
      ..writeln('$heading ${_singleLine(task.name)}')
      ..writeln('date:${_formatTaskDate(task)}')
      ..writeln('priority:${task.priority.label}')
      ..writeln('tags:${task.tags.map(_singleLine).join(',')}')
      ..write('checklist:${_singleLine(checklistNameOf(task.checklistId))}');

    if (task.description.isNotEmpty) {
      buffer
        ..write('\n\n')
        ..write(_normalizeLineEndings(task.description));
    }
    return buffer.toString();
  }

  String _formatTaskDate(Task task) {
    final start = task.startTime;
    if (start == null) return '';
    final end = task.endTime;
    final formattedStart = _formatDateTime(start, isAllDay: task.isAllDay);
    if (end == null) return formattedStart;
    return '$formattedStart --> ${_formatDateTime(end, isAllDay: task.isAllDay)}';
  }

  String _formatDateTime(DateTime value, {required bool isAllDay}) {
    final date =
        '${value.year}-${_twoDigits(value.month)}-${_twoDigits(value.day)}';
    if (isAllDay) return date;
    return '$date ${_twoDigits(value.hour)}:${_twoDigits(value.minute)}';
  }

  String _singleLine(String value) =>
      _normalizeLineEndings(value).replaceAll('\n', ' ');

  String _normalizeLineEndings(String value) =>
      value.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

  String _twoDigits(int value) => value.toString().padLeft(2, '0');
}
