import 'package:isar_community/isar.dart';
import 'package:my_dida/features/checklist/models/checklist.dart';
import 'package:my_dida/features/checklist/models/checklist_column.dart';
import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/models/checklist_root_order.dart';
import 'package:my_dida/features/checklist/models/checklist_view_preference.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';
import 'package:my_dida/features/data_transfer/utils/dida_csv_parser.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/notification.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_notification.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

enum DidaImportIssueSeverity { warning, error }

class DidaImportIssue {
  const DidaImportIssue(this.severity, this.message, {this.row, this.title});

  final DidaImportIssueSeverity severity;
  final String message;
  final int? row;
  final String? title;
}

class DidaImportReport {
  DidaImportReport({required this.issues, this.importedTasks = 0});

  final List<DidaImportIssue> issues;
  final int importedTasks;

  bool get hasErrors =>
      issues.any((i) => i.severity == DidaImportIssueSeverity.error);

  List<DidaImportIssue> get warnings => issues
      .where((i) => i.severity == DidaImportIssueSeverity.warning)
      .toList();

  List<DidaImportIssue> get errors =>
      issues.where((i) => i.severity == DidaImportIssueSeverity.error).toList();
}

class DidaImportException implements Exception {
  const DidaImportException(this.report);

  final DidaImportReport report;

  @override
  String toString() =>
      '滴答 CSV 预检失败：${report.errors.map((e) => '第${e.row ?? '-'}行 ${e.message}').join('；')}';
}

class DidaImportService {
  DidaImportService(this._isar);
  final Isar _isar;
  static const int spacing = 65536;
  static bool _timeZonesInitialized = false;

  static void _ensureTimeZones() {
    if (_timeZonesInitialized) return;
    tzdata.initializeTimeZones();
    _timeZonesInitialized = true;
  }

  Future<DidaImportReport> importCsv(String csvText) async {
    final plan = _preflight(csvText);
    if (plan.report.hasErrors) throw DidaImportException(plan.report);
    await _write(plan);
    return DidaImportReport(
      issues: plan.report.issues,
      importedTasks: plan.rows.length,
    );
  }

  DidaImportReport preview(String csvText) => _preflight(csvText).report;

  _Plan _preflight(String csvText) {
    _ensureTimeZones();
    final matrix = DidaCsvParser.parseCsv(csvText);
    final issues = <DidaImportIssue>[];
    if (matrix.isEmpty) {
      return _Plan(
        [],
        issues
          ..add(const DidaImportIssue(DidaImportIssueSeverity.error, 'CSV 为空')),
      );
    }
    const required = [
      'List Name',
      'Title',
      'Content',
      'Kind',
      'Status',
      'taskId',
      'projectKind',
    ];
    final headerIndex = matrix.indexWhere((row) {
      final fields = row.map((field) => field.trim()).toSet();
      return required.every(fields.contains);
    });
    if (headerIndex < 0) {
      return _Plan(
        [],
        issues..add(
          const DidaImportIssue(
            DidaImportIssueSeverity.error,
            '未找到有效的滴答 CSV 表头',
          ),
        ),
      );
    }
    final header = matrix[headerIndex].map((e) => e.trim()).toList();
    for (final name in required) {
      if (!header.contains(name)) {
        issues.add(
          DidaImportIssue(DidaImportIssueSeverity.error, '缺少必需列 $name'),
        );
      }
    }
    if (issues.isNotEmpty) return _Plan([], issues);
    String value(List<String> row, String name) {
      final index = header.indexOf(name);
      return index < 0 || index >= row.length ? '' : row[index].trim();
    }

    final rows = <_Row>[];
    final ids = <String, _Row>{};
    final listFacts = <String, _ListFacts>{};
    for (var index = headerIndex + 1; index < matrix.length; index++) {
      final source = matrix[index];
      final title = value(source, 'Title');
      final externalId = value(source, 'taskId');
      if (source.every((cell) => cell.trim().isEmpty)) continue;
      var shouldSkip = false;
      void error(String message) {
        shouldSkip = true;
        issues.add(
          DidaImportIssue(
            DidaImportIssueSeverity.warning,
            '已跳过该行：$message',
            row: index + 1,
            title: title,
          ),
        );
      }

      void warning(String message) => issues.add(
        DidaImportIssue(
          DidaImportIssueSeverity.warning,
          message,
          row: index + 1,
          title: title,
        ),
      );
      if (externalId.isEmpty) error('taskId 不能为空');
      if (ids.containsKey(externalId)) error('taskId 重复：$externalId');
      final kind = value(source, 'Kind').toUpperCase();
      if (kind != 'TEXT' && kind != 'CHECKLIST') error('不支持的 Kind：$kind');
      final projectKind = value(source, 'projectKind').toUpperCase();
      if (projectKind != 'TASK') error('第一期仅支持 projectKind=TASK');
      final status = value(source, 'Status');
      final completedText = value(source, 'Completed Time');
      DateTime? completedAt;
      if (status == '0') {
        if (completedText.isNotEmpty) warning('未完成任务的 Completed Time 已忽略');
      } else if (status == '2') {
        completedAt = _date(completedText);
        if (completedAt == null) error('已完成任务必须有有效的 Completed Time');
      } else {
        error('不支持的 Status：$status');
      }
      final createdText = value(source, 'Created Time');
      final createdAt = _date(createdText);
      if (createdText.isNotEmpty && createdAt == null) {
        error('Created Time 无法解析');
      }
      final startText = value(source, 'Start Date');
      final dueText = value(source, 'Due Date');
      final start = _date(startText);
      final due = _date(dueText);
      if (startText.isNotEmpty && start == null) error('Start Date 无法解析');
      if (dueText.isNotEmpty && due == null) error('Due Date 无法解析');
      final isAllDay = _bool(value(source, 'Is All Day'));
      final timezoneName = value(source, 'Timezone');
      final location = _location(timezoneName);
      if (timezoneName.isNotEmpty && location == null) {
        warning('未知时区 $timezoneName，已按设备本地时区导入');
      }
      TaskTime importedTime;
      try {
        final wallStart = _localWall(start, location);
        final wallDue = _localWall(due, location);
        final point = wallStart ?? wallDue;
        final isRange =
            wallStart != null &&
            wallDue != null &&
            !wallStart.isAtSameMomentAs(wallDue);
        importedTime = TaskTime(
          startTime: point,
          endTime: isRange ? wallDue : null,
          isAllDay: isAllDay,
        );
      } catch (exception) {
        error('任务时间无效：$exception');
        importedTime = TaskTime();
      }
      final priorityText = value(source, 'Priority');
      final priority = switch (priorityText) {
        '1' => TaskPriority.low,
        '3' => TaskPriority.medium,
        '5' => TaskPriority.high,
        '0' || '' => TaskPriority.none,
        _ => TaskPriority.none,
      };
      if (!const {'', '0', '1', '3', '5'}.contains(priorityText)) {
        warning('未知优先级 $priorityText，已按无优先级导入');
      }
      final checklistFlag = value(source, 'Is Check list').toUpperCase();
      if (checklistFlag.isNotEmpty &&
          (checklistFlag == 'Y') != (kind == 'CHECKLIST')) {
        warning('Is Check list 与 Kind 冲突，已以 Kind 为准');
      }
      final content = value(source, 'Content');
      final parsed = _content(kind, content);
      final listName = value(source, 'List Name').isEmpty
          ? 'Inbox'
          : value(source, 'List Name');
      final viewText = value(source, 'View Mode').toUpperCase();
      final viewMode = viewText == 'KANBAN'
          ? ChecklistViewMode.kanban
          : ChecklistViewMode.list;
      if (viewText.isNotEmpty && viewText != 'KANBAN' && viewText != 'LIST') {
        error('无效的 View Mode：$viewText');
      }
      final facts = _ListFacts(
        value(source, 'Folder Name'),
        viewMode,
        projectKind,
      );
      final key = _key(listName);
      if (key == 'inbox' && facts.folder.isNotEmpty) {
        error('收集箱不能属于文件夹');
      }
      if (listFacts.containsKey(key) && listFacts[key] != facts) {
        error('同一清单的 Folder Name、View Mode 或 projectKind 不一致');
      }
      final row = _Row(
        line: index + 1,
        externalId: externalId,
        parentId: value(source, 'parentId'),
        listName: listName,
        folderName: facts.folder,
        viewMode: viewMode,
        columnName: value(source, 'Column Name'),
        columnWeight: _number(value(source, 'Column Order')),
        taskWeight: _number(value(source, 'Order')),
        title: title.isEmpty ? '无标题' : title,
        description: parsed.$1,
        checkpoints: parsed.$2,
        tags: DidaCsvParser.parseTags(value(source, 'Tags')),
        time: importedTime,
        priority: priority,
        completedAt: completedAt,
        createdAt: createdAt,
        reminder: value(source, 'Reminder'),
        repeat: value(source, 'Repeat'),
      );
      if (shouldSkip) continue;
      listFacts[key] = facts;
      rows.add(row);
      if (externalId.isNotEmpty) ids[externalId] = row;
    }
    for (final row in rows) {
      if (row.parentId.isEmpty) continue;
      final parent = ids[row.parentId];
      if (parent == null ||
          identical(parent, row) ||
          _key(parent.listName) != _key(row.listName) ||
          _cycles(row, ids)) {
        issues.add(
          DidaImportIssue(
            DidaImportIssueSeverity.warning,
            '父引用缺失、跨清单、自引用或成环，已降级为顶层任务',
            row: row.line,
            title: row.title,
          ),
        );
        row.parentId = '';
      }
    }
    return _Plan(rows, issues);
  }

  Future<void> _write(_Plan plan) async {
    await _isar.writeTxn(() async {
      await _isar.tasks.clear();
      await _isar.checklistColumns.clear();
      await _isar.checklists.clear();
      await _isar.checklistFolders.clear();
      await _isar.checklistRootOrders.clear();
      final folderIds = <String, int>{};
      final folders =
          plan.rows
              .map((r) => r.folderName)
              .where((n) => n.isNotEmpty)
              .toSet()
              .toList()
            ..sort((a, b) => _key(a).compareTo(_key(b)));
      for (var i = 0; i < folders.length; i++) {
        final folder = ChecklistFolder(
          name: folders[i],
          sortOrder: (i + 1) * spacing,
        );
        await _isar.checklistFolders.put(folder);
        folderIds[_key(folders[i])] = folder.id;
      }
      final checklistIds = <String, int>{};
      final facts = <String, _Row>{
        for (final r in plan.rows) _key(r.listName): r,
      };
      final inbox = Checklist(
        name: '收集箱',
        role: ChecklistRole.inbox,
        sortOrder: spacing,
      );
      await _isar.checklists.put(inbox);
      checklistIds['inbox'] = inbox.id;
      var listOrder = spacing;
      for (final entry in facts.entries.where((e) => e.key != 'inbox')) {
        final row = entry.value;
        final checklist = Checklist(
          name: row.listName,
          folderId: folderIds[_key(row.folderName)],
          sortOrder: listOrder += spacing,
        );
        await _isar.checklists.put(checklist);
        final importedPreference = ChecklistViewPreference.defaultsFor(
          ChecklistRef(id: checklist.id, name: checklist.name),
        )..viewMode = row.viewMode;
        await _isar.checklistViewPreferences.put(importedPreference);
        checklistIds[entry.key] = checklist.id;
      }
      final columnIds = <String, int>{};
      for (final entry in checklistIds.entries) {
        final columns =
            plan.rows
                .where(
                  (r) =>
                      _key(r.listName) == entry.key && r.columnName.isNotEmpty,
                )
                .toList()
              ..sort((a, b) => a.columnWeight.compareTo(b.columnWeight));
        var order = 0;
        for (final name in columns.map((r) => r.columnName).toSet()) {
          final column = ChecklistColumn(
            checklistId: entry.value,
            name: name,
            sortOrder: order += spacing,
          );
          await _isar.checklistColumns.put(column);
          columnIds['${entry.value}:${_key(name)}'] = column.id;
        }
      }
      final taskIds = <String, int>{};
      final sorted = [...plan.rows]
        ..sort((a, b) => a.taskWeight.compareTo(b.taskWeight));
      var taskOrder = 0;
      for (final row in sorted) {
        final checklistId = checklistIds[_key(row.listName)]!;
        final task = Task(
          name: row.title,
          description: row.description,
          checkpoints: row.checkpoints,
          initialTime: row.time,
          initialCreatedAt: row.createdAt,
          completedAt: row.completedAt,
          checklistId: checklistId,
          columnId: row.parentId.isEmpty
              ? columnIds['$checklistId:${_key(row.columnName)}']
              : null,
          sortOrder: taskOrder += spacing,
          priority: row.priority,
          tags: row.tags,
          rrule: RepeatPattern.parse(row.repeat),
        );
        await _isar.tasks.put(task);
        for (final offset in _reminderOffsets(row.reminder)) {
          final notification = Notification(
            kind: NotificationKind.timedTask,
            offsetMinutes: offset,
          );
          await _isar.notifications.put(notification);
          await _isar.taskNotifications.put(
            TaskNotification(taskId: task.id, notificationId: notification.id),
          );
        }
        taskIds[row.externalId] = task.id;
      }
      for (final row in sorted.where((r) => r.parentId.isNotEmpty)) {
        final task = await _isar.tasks.get(taskIds[row.externalId]!);
        if (task != null) {
          task
            ..parentTaskId = taskIds[row.parentId]
            ..columnId = null;
          await _isar.tasks.put(task);
        }
      }
    });
  }

  static String _key(String value) => value.trim().toLowerCase();

  static double _number(String value) => double.tryParse(value) ?? 0;

  static bool _bool(String value) =>
      const {'true', 'y', '1'}.contains(value.toLowerCase());

  static List<int> _reminderOffsets(String value) {
    final offsets = <int>[];
    final pattern = RegExp(r'-?P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?)?');
    for (final match in pattern.allMatches(value.toUpperCase())) {
      final minutes =
          (int.tryParse(match[1] ?? '') ?? 0) * 1440 +
          (int.tryParse(match[2] ?? '') ?? 0) * 60 +
          (int.tryParse(match[3] ?? '') ?? 0);
      if (minutes > 0 || match.group(0)!.contains('T0M')) offsets.add(minutes);
    }
    return offsets;
  }

  /// 将 CSV 中的时间解析为真实 UTC 瞬间，保留原始偏移语义。
  static DateTime? _date(String value) {
    if (value.trim().isEmpty) return null;
    final normalized = value.replaceFirstMapped(
      RegExp(r'([+-])(\d{2})(\d{2})$'),
      (m) => '${m[1]}${m[2]}:${m[3]}',
    );
    return DateTime.tryParse(normalized)?.toUtc();
  }

  static tz.Location? _location(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    try {
      return tz.getLocation(trimmed);
    } on tz.LocationNotFoundException {
      return null;
    }
  }

  /// 将 UTC 瞬间转换为任务时区下的本地钟表时间。
  static DateTime? _localWall(DateTime? value, tz.Location? location) {
    if (value == null) return null;
    final local = location == null
        ? value.toLocal()
        : tz.TZDateTime.from(value.toUtc(), location);
    return DateTime(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
      local.millisecond,
      local.microsecond,
    );
  }

  static (String, List<CheckPoint>) _content(String kind, String content) {
    if (kind != 'CHECKLIST') return (content, const []);
    final description = <String>[];
    final checkpoints = <CheckPoint>[];
    final checkpointPattern = RegExp(r'^([▫▪])\s*(.*)$');
    for (final line in content.split(RegExp(r'\r\n|[\n\r\u2028\u2029]'))) {
      final trimmed = line.trim();
      final match = checkpointPattern.firstMatch(trimmed);
      if (match != null) {
        checkpoints.add(
          CheckPoint(
            name: match.group(2)!.trim(),
            isDone: match.group(1) == '▪',
          ),
        );
      } else {
        description.add(line);
      }
    }
    return (description.join('\n').trim(), checkpoints);
  }

  static bool _cycles(_Row start, Map<String, _Row> ids) {
    final seen = <String>{start.externalId};
    var parentId = start.parentId;
    while (parentId.isNotEmpty) {
      if (!seen.add(parentId)) return true;
      parentId = ids[parentId]?.parentId ?? '';
    }
    return false;
  }
}

class _Plan {
  _Plan(this.rows, List<DidaImportIssue> issues)
    : report = DidaImportReport(issues: issues);
  final List<_Row> rows;
  final DidaImportReport report;
}

class _ListFacts {
  const _ListFacts(this.folder, this.viewMode, this.projectKind);

  final String folder;
  final ChecklistViewMode viewMode;
  final String projectKind;

  @override
  bool operator ==(Object other) =>
      other is _ListFacts &&
      DidaImportService._key(folder) == DidaImportService._key(other.folder) &&
      viewMode == other.viewMode &&
      projectKind == other.projectKind;

  @override
  int get hashCode =>
      Object.hash(DidaImportService._key(folder), viewMode, projectKind);
}

class _Row {
  _Row({
    required this.line,
    required this.externalId,
    required this.parentId,
    required this.listName,
    required this.folderName,
    required this.viewMode,
    required this.columnName,
    required this.columnWeight,
    required this.taskWeight,
    required this.title,
    required this.description,
    required this.checkpoints,
    required this.tags,
    required this.time,
    required this.priority,
    required this.completedAt,
    required this.createdAt,
    required this.reminder,
    required this.repeat,
  });

  final int line;
  final String externalId;
  String parentId;
  final String listName;
  final String folderName;
  final ChecklistViewMode viewMode;
  final String columnName;
  final double columnWeight;
  final double taskWeight;
  final String title;
  final String description;
  final List<CheckPoint> checkpoints;
  final List<String> tags;
  final TaskTime time;
  final TaskPriority priority;
  final DateTime? completedAt;
  final DateTime? createdAt;
  final String reminder;
  final String repeat;
}
