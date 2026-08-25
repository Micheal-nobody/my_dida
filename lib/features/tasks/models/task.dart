import 'package:flutter/material.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task_notification_configuration.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/models/task_timezone.dart';
import 'package:my_dida/shared/models/revertible_entity.dart';

part 'task.g.dart';

enum TaskPriority {
  none,
  low,
  medium,
  high;

  static TaskPriority fromLabel(String label) =>
      values.firstWhere((item) => item.label == label, orElse: () => none);

  Color get color => switch (this) {
    high => Colors.red,
    medium => Colors.orange,
    low => Colors.blue,
    none => Colors.grey,
  };

  String get label => switch (this) {
    high => '高优先级',
    medium => '中优先级',
    low => '低优先级',
    none => '无优先级',
  };
}

@Collection()
class Task extends RevertibleEntity {
  Task({
    required this.name,
    this.description = '',
    bool isDone = false,
    this.isPinned = false,
    this.deletedAt,
    this.checkpoints = const [],
    TaskTime? initialTime,
    DateTime? initialCreatedAt,
    DateTime? completedAt,
    this.parentTaskId,
    this.columnId,
    this.sortOrder = 0,
    this.checklistId = 1,
    RepeatPattern? rrule,
    this.priority = TaskPriority.none,
    this.tags = const [],
    this.revision = 0,
    bool notificationEnabled = false,
    int? reminderOffsetMinutes,
    List<int> reminderOffsets = const [],
    List<AllDayReminder> allDayReminders = const [],
  }) : createdAt = (initialCreatedAt ?? DateTime.now()).toUtc(),
       completedAt =
           completedAt?.toUtc() ?? (isDone ? DateTime.now().toUtc() : null),
       time = initialTime ?? TaskTime(),
       initialNotifications = notificationEnabled
           ? [
               ...(reminderOffsets.isNotEmpty
                       ? reminderOffsets
                       : reminderOffsetMinutes == null
                       ? const <int>[]
                       : [reminderOffsetMinutes])
                   .map(
                     (offset) => TaskNotificationConfiguration.timed(
                       offsetMinutes: offset,
                     ),
                   ),
               ...allDayReminders.map(
                 (item) => TaskNotificationConfiguration.allDay(
                   daysBefore: item.daysBefore,
                   hour: item.hour,
                   minute: item.minute,
                   preferredUtcOffsetMinutes: item.preferredUtcOffsetMinutes,
                 ),
               ),
             ]
           : [] {
    time.validate();
    if (rrule != null) this.rrule = rrule;
  }

  factory Task.fromJson(Map<String, dynamic> json) {
    final timeJson = json['time'] is Map
        ? Map<String, dynamic>.from(json['time'] as Map)
        : null;
    final task = Task(
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      isDone: json['isDone'] == true,
      completedAt: _date(json['completedAt']),
      initialCreatedAt: _date(json['createdAt']),
      isPinned: json['isPinned'] == true,
      deletedAt: _date(json['deletedAt']),
      checkpoints: (json['checkpoints'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (cp) => CheckPoint(
              name: cp['name']?.toString() ?? '',
              isDone: cp['isDone'] == true,
            ),
          )
          .toList(),
      initialTime: TaskTime(
        startTime: _date(timeJson?['startTime']),
        endTime: _date(timeJson?['endTime']),
        timezone: TaskTimezone.normalizeOrFallback(
          timeJson?['timezone']?.toString(),
        ),
        isAllDay: timeJson?['isAllDay'] == true,
        isFloating: timeJson?['isFloating'] == true,
      ),
      parentTaskId: json['parentTaskId'] as int?,
      columnId: json['columnId'] as int?,
      sortOrder: json['sortOrder'] as int? ?? 0,
      checklistId: json['checklistId'] as int? ?? 1,
      rrule: RepeatPattern.parse(json['rrule']?.toString()),
      priority: TaskPriority.values[json['priority'] as int? ?? 0],
      tags: List<String>.from(json['tags'] as List? ?? const []),
      revision: json['revision'] as int? ?? 0,
    );
    if (json['id'] != null) task.id = json['id'] as int;
    return task;
  }

  static DateTime? _date(dynamic value) =>
      value == null || value.toString().isEmpty
      ? null
      : DateTime.parse(value.toString());

  String name;
  String description;
  bool isPinned;
  @Index()
  DateTime? deletedAt;
  List<CheckPoint> checkpoints;
  DateTime createdAt;
  @Index()
  DateTime? completedAt;
  TaskTime time;
  @Index()
  int? parentTaskId;

  int sortOrder;
  @Index()
  int? checklistId;
  @Index()
  int? columnId;

  @Name('rrule')
  String? rruleString;
  @Index()
  @enumerated
  TaskPriority priority;
  List<String> tags;
  int revision;

  @ignore
  List<TaskNotificationConfiguration> initialNotifications;

  @ignore
  bool get notificationEnabled => initialNotifications.isNotEmpty;

  set notificationEnabled(bool value) {
    if (!value) initialNotifications = [];
  }

  @ignore
  List<int> get reminderOffsets => initialNotifications
      .where((item) => item.offsetMinutes != null)
      .map((item) => item.offsetMinutes!)
      .toList();

  set reminderOffsets(List<int> values) {
    initialNotifications = [
      ...initialNotifications.where((item) => item.offsetMinutes == null),
      ...values.map(
        (value) => TaskNotificationConfiguration.timed(offsetMinutes: value),
      ),
    ];
  }

  @ignore
  int? get reminderOffsetMinutes => reminderOffsets.firstOrNull;

  set reminderOffsetMinutes(int? value) {
    if (value != null && reminderOffsets.isEmpty) reminderOffsets = [value];
  }

  @ignore
  List<AllDayReminder> get allDayReminders => initialNotifications
      .where((item) => item.daysBefore != null)
      .map(
        (item) => AllDayReminder(
          daysBefore: item.daysBefore!,
          hour: item.hour!,
          minute: item.minute!,
          preferredUtcOffsetMinutes: item.preferredUtcOffsetMinutes,
        ),
      )
      .toList();

  set allDayReminders(List<AllDayReminder> values) {
    initialNotifications = [
      ...initialNotifications.where((item) => item.daysBefore == null),
      ...values.map(
        (item) => TaskNotificationConfiguration.allDay(
          daysBefore: item.daysBefore,
          hour: item.hour,
          minute: item.minute,
          preferredUtcOffsetMinutes: item.preferredUtcOffsetMinutes,
        ),
      ),
    ];
  }

  @ignore
  bool get isDone => completedAt != null;

  set isDone(bool value) =>
      completedAt = value ? (completedAt ?? DateTime.now().toUtc()) : null;

  @ignore
  bool get isAllDay => time.isAllDay;

  @ignore
  DateTime? get startTime => time.startTime;

  @ignore
  DateTime? get endTime => time.endTime;

  @ignore
  DateTime? get scheduleAnchor => time.startTime;

  @ignore
  RepeatPattern get rrule => RepeatPattern.parse(rruleString);

  set rrule(RepeatPattern pattern) =>
      rruleString = pattern.isNone ? null : pattern.toRRuleString();

  Task copyWith({
    String? name,
    String? description,
    bool? isDone,
    bool? isPinned,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    List<CheckPoint>? checkpoints,
    int? parentTaskId,
    int? checklistId,
    RepeatPattern? rrule,
    List<int>? subTaskIds,
    TaskPriority? priority,
    List<String>? tags,
    DateTime? completedAt,
    int? columnId,
    int? sortOrder,
    TaskTime? time,
    bool copyId = true,
    bool? notificationEnabled,
    int? reminderOffsetMinutes,
    List<int>? reminderOffsets,
    List<AllDayReminder>? allDayReminders,
  }) {
    final copy = Task(
      name: name ?? this.name,
      description: description ?? this.description,
      isDone: isDone ?? this.isDone,
      isPinned: isPinned ?? this.isPinned,
      deletedAt: clearDeletedAt ? null : deletedAt ?? this.deletedAt,
      checkpoints:
          checkpoints ??
          this.checkpoints
              .map((cp) => CheckPoint(name: cp.name, isDone: cp.isDone))
              .toList(),
      initialTime: time ?? this.time.copyWith(),
      initialCreatedAt: createdAt,
      completedAt: completedAt ?? ((isDone == false) ? null : this.completedAt),
      parentTaskId: parentTaskId ?? this.parentTaskId,
      columnId: columnId ?? this.columnId,
      sortOrder: sortOrder ?? this.sortOrder,
      checklistId: checklistId ?? this.checklistId,
      rrule: rrule ?? this.rrule,
      priority: priority ?? this.priority,
      tags: tags ?? List<String>.from(this.tags),
      revision: revision,
      notificationEnabled: notificationEnabled ?? this.notificationEnabled,
      reminderOffsetMinutes:
          reminderOffsetMinutes ?? this.reminderOffsetMinutes,
      reminderOffsets: reminderOffsets ?? this.reminderOffsets,
      allDayReminders: allDayReminders ?? this.allDayReminders,
    );
    if (copyId) {
      copy.id = id;
    }
    return copy;
  }

  @ignore
  @override
  String get displayName => name;

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'isDone': isDone,
    'createdAt': createdAt.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
    'isPinned': isPinned,
    'deletedAt': deletedAt?.toIso8601String(),
    'parentTaskId': parentTaskId,
    'columnId': columnId,
    'sortOrder': sortOrder,
    'checklistId': checklistId,
    'rrule': rruleString,
    'priority': priority.index,
    'tags': tags,
    'revision': revision,
    'time': {
      'startTime': startTime?.toIso8601String(),
      'endTime': endTime?.toIso8601String(),
      'timezone': time.timezone,
      'isAllDay': isAllDay,
      'isFloating': time.isFloating,
    },
    'checkpoints': checkpoints
        .map((cp) => {'name': cp.name, 'isDone': cp.isDone})
        .toList(),
  };
}
