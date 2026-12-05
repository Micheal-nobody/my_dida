import 'package:my_dida/features/tasks/models/task.dart';

class TaskMarkdownExporter {
  const TaskMarkdownExporter();

  String format(
    Iterable<Task> tasks, {
    required String Function(int? checklistId) checklistNameOf,
  }) => tasks
      .map((task) => _formatTask(task, checklistNameOf: checklistNameOf))
      .join('\n\n');

  String fileName(DateTime now) {
    final date = _twoDigits(now.month);
    final day = _twoDigits(now.day);
    final hour = _twoDigits(now.hour);
    final minute = _twoDigits(now.minute);
    final second = _twoDigits(now.second);
    return 'tasks_${now.year}$date${day}_$hour$minute$second.md';
  }

  String _formatTask(
    Task task, {
    required String Function(int? checklistId) checklistNameOf,
  }) {
    final buffer = StringBuffer()
      ..writeln('# ${_singleLine(task.name)}')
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
