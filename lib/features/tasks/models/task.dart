import 'package:flutter/material.dart';
import 'package:isar_community/isar.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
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
    bool isAllDay = false,
    this.description = '',
    bool isDone = false,
    this.isPinned = false,
    this.deletedAt,
    this.checkpoints = const [],
    DateTime? startTime,
    DateTime? endTime,
    TaskTime? initialTime,
    DateTime? initialCreatedAt,
    DateTime? completedAt,
    this.parentTaskId,
    this.subTaskIds = const [],
    this.columnId,
    this.sortOrder = 0,
    this.checklistId = 1,
    RepeatPattern? rrule,
    this.notificationEnabled = false,
    this.reminderOffsetMinutes,
    this.reminderOffsets = const [],
    this.allDayReminders = const [],
    this.priority = TaskPriority.none,
    this.tags = const [],
    String? timezone,
    bool isFloating = false,
  }) : usesDefaultTimezone = initialTime == null && timezone == null,
       createdAt = (initialCreatedAt ?? DateTime.now()).toUtc(),
       completedAt =
           completedAt?.toUtc() ?? (isDone ? DateTime.now().toUtc() : null),
       time =
           initialTime ??
           _legacyTime(
             timezone == null ? _wallValue(startTime) : startTime,
             timezone == null ? _wallValue(endTime) : endTime,
             timezone ?? 'UTC',
             isAllDay,
             isFloating,
           ) {
    this.time.validate();
    if (rrule != null) this.rrule = rrule;
    if (reminderOffsetMinutes == null && reminderOffsets.isNotEmpty) {
      reminderOffsetMinutes = reminderOffsets.first;
    }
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
      startTime: _date(timeJson?['startTime'] ?? json['startTime']),
      endTime: _date(timeJson?['endTime'] ?? json['endTime']),
      timezone: timeJson?['timezone']?.toString() ?? 'Asia/Shanghai',
      isAllDay: timeJson?['isAllDay'] == true || json['isAllDay'] == true,
      isFloating: timeJson?['isFloating'] == true,
      parentTaskId: json['parentTaskId'] as int?,
      columnId: json['columnId'] as int?,
      sortOrder: json['sortOrder'] as int? ?? 0,
      checklistId: json['checklistId'] as int? ?? 1,
      rrule: RepeatPattern.parse(json['rrule']?.toString()),
      notificationEnabled: json['notificationEnabled'] == true,
      reminderOffsetMinutes: json['reminderOffsetMinutes'] as int?,
      reminderOffsets: List<int>.from(
        json['reminderOffsets'] as List? ?? const [],
      ),
      allDayReminders: (json['allDayReminders'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (item) => AllDayReminder(
              daysBefore: item['daysBefore'] as int? ?? 0,
              hour: item['hour'] as int? ?? 9,
              minute: item['minute'] as int? ?? 0,
              preferredUtcOffsetMinutes:
                  item['preferredUtcOffsetMinutes'] as int?,
            ),
          )
          .toList(),
      priority: TaskPriority.values[json['priority'] as int? ?? 0],
      tags: List<String>.from(json['tags'] as List? ?? const []),
    );
    if (json['id'] != null) task.id = json['id'] as int;
    return task;
  }

  static DateTime? _date(dynamic value) =>
      value == null || value.toString().isEmpty
      ? null
      : DateTime.parse(value.toString());

  static DateTime? _wallValue(DateTime? value) => value == null
      ? null
      : DateTime.utc(
          value.year,
          value.month,
          value.day,
          value.hour,
          value.minute,
          value.second,
          value.millisecond,
          value.microsecond,
        );

  static TaskTime _legacyTime(
    DateTime? start,
    DateTime? end,
    String timezone,
    bool isAllDay,
    bool isFloating,
  ) {
    // 旧 API 把时间点放在 startTime；新模型统一转换为“仅 endTime”。
    if (start != null && end == null) {
      return TaskTime(
        endTime: start,
        timezone: timezone,
        isAllDay: isAllDay,
        isFloating: isFloating,
      );
    }
    return TaskTime(
      startTime: start,
      endTime: end,
      timezone: timezone,
      isAllDay: isAllDay,
      isFloating: isFloating,
    );
  }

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
  @ignore
  bool usesDefaultTimezone;
  @Index()
  int? parentTaskId;

  /// 仅为旧 UI 过渡保留，不持久化；真实关系由 parentTaskId 查询。
  @ignore
  List<int> subTaskIds;
  @Index()
  int? columnId;
  int sortOrder;
  @Index()
  int? checklistId;
  @Name('rrule')
  String? rruleString;
  bool notificationEnabled;
  int? reminderOffsetMinutes;
  List<int> reminderOffsets;
  List<AllDayReminder> allDayReminders;
  @Index()
  @enumerated
  TaskPriority priority;
  List<String> tags;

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
  DateTime? get scheduleAnchor => time.scheduleKind == TaskScheduleKind.range
      ? time.startTime
      : time.endTime;

  @ignore
  RepeatPattern get rrule => RepeatPattern.parse(rruleString);

  set rrule(RepeatPattern pattern) =>
      rruleString = pattern.isNone ? null : pattern.toRRuleString();

  ChecklistVO getChecklist(List<ChecklistVO> all) =>
      all.firstWhere((item) => item.id == checklistId, orElse: () => all.first);

  String getChecklistName(List<ChecklistVO> all) => getChecklist(all).name;

  Task copyWith({
    String? name,
    bool? isAllDay,
    String? description,
    bool? isDone,
    bool? isPinned,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    List<CheckPoint>? checkpoints,
    DateTime? startTime,
    DateTime? endTime,
    int? parentTaskId,
    int? checklistId,
    RepeatPattern? rrule,
    List<int>? subTaskIds,
    bool? notificationEnabled,
    int? reminderOffsetMinutes,
    List<int>? reminderOffsets,
    List<AllDayReminder>? allDayReminders,
    TaskPriority? priority,
    List<String>? tags,
    DateTime? completedAt,
    int? columnId,
    int? sortOrder,
    TaskTime? time,
    bool copyId = true,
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
      initialTime:
          time ??
          (startTime == null && endTime == null && isAllDay == null
              ? this.time.copyWith()
              : startTime != null &&
                    endTime == null &&
                    this.time.scheduleKind == TaskScheduleKind.deadline
              ? TaskTime(
                  endTime: startTime,
                  timezone: this.time.timezone,
                  isAllDay: isAllDay ?? this.isAllDay,
                  isFloating: this.time.isFloating,
                )
              : _legacyTime(
                  startTime ?? this.time.startTime,
                  endTime ?? this.time.endTime,
                  this.time.timezone,
                  isAllDay ?? this.isAllDay,
                  this.time.isFloating,
                )),
      initialCreatedAt: createdAt,
      completedAt: completedAt ?? ((isDone == false) ? null : this.completedAt),
      parentTaskId: parentTaskId ?? this.parentTaskId,
      subTaskIds: subTaskIds ?? List<int>.from(this.subTaskIds),
      columnId: columnId ?? this.columnId,
      sortOrder: sortOrder ?? this.sortOrder,
      checklistId: checklistId ?? this.checklistId,
      rrule: rrule ?? this.rrule,
      notificationEnabled: notificationEnabled ?? this.notificationEnabled,
      reminderOffsetMinutes:
          reminderOffsetMinutes ?? this.reminderOffsetMinutes,
      reminderOffsets: reminderOffsets ?? List<int>.from(this.reminderOffsets),
      allDayReminders:
          allDayReminders ??
          this.allDayReminders.map((item) => item.copy()).toList(),
      priority: priority ?? this.priority,
      tags: tags ?? List<String>.from(this.tags),
    );
    if(copyId){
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
    'notificationEnabled': notificationEnabled,
    'reminderOffsetMinutes': reminderOffsetMinutes,
    'reminderOffsets': reminderOffsets,
    'allDayReminders': allDayReminders
        .map(
          (item) => {
            'daysBefore': item.daysBefore,
            'hour': item.hour,
            'minute': item.minute,
            'preferredUtcOffsetMinutes': item.preferredUtcOffsetMinutes,
          },
        )
        .toList(),
    'priority': priority.index,
    'tags': tags,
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
