import 'package:flutter/material.dart';
import 'package:my_dida/features/tasks/models/all_day_reminder.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/features/tasks/models/task.dart';
import 'package:my_dida/features/tasks/models/task_time.dart';
import 'package:my_dida/features/tasks/services/task_time_domain.dart';

class TaskScheduleEditResult {
  const TaskScheduleEditResult({
    required this.time,
    required this.repeat,
    required this.notificationEnabled,
    this.reminderOffsets = const [],
    this.allDayReminders = const [],
  });

  final TaskTime time;
  final RepeatPattern repeat;
  final bool notificationEnabled;
  final List<int> reminderOffsets;
  final List<AllDayReminder> allDayReminders;
}

class TaskScheduleEditor extends StatefulWidget {
  const TaskScheduleEditor({
    required this.initialTime,
    required this.initialRepeat,
    required this.notificationEnabled,
    required this.reminderOffsets,
    required this.allDayReminders,
    super.key,
  });

  final TaskTime initialTime;
  final RepeatPattern initialRepeat;
  final bool notificationEnabled;
  final List<int> reminderOffsets;
  final List<AllDayReminder> allDayReminders;

  static Future<TaskScheduleEditResult?> show(
    BuildContext context, {
    Task? task,
    TaskTime? initialTime,
  }) => showDialog<TaskScheduleEditResult>(
    context: context,
    builder: (_) => TaskScheduleEditor(
      initialTime: initialTime ?? task?.time ?? TaskTime(timezone: 'UTC'),
      initialRepeat: task?.rrule ?? const RepeatPattern.none(),
      notificationEnabled: task?.notificationEnabled ?? false,
      reminderOffsets: task?.reminderOffsets ?? const [],
      allDayReminders: task?.allDayReminders ?? const [],
    ),
  );

  @override
  State<TaskScheduleEditor> createState() => _TaskScheduleEditorState();
}

class _TaskScheduleEditorState extends State<TaskScheduleEditor> {
  final _domain = TaskTimeDomain();
  late TaskScheduleKind _kind;
  late TaskTimeMode _mode;
  late String _timezone;
  late DateTime _startDate;
  late DateTime _endDate;
  late TimeOfDay _startClock;
  late TimeOfDay _endClock;
  late RepeatType _repeatType;
  late int _repeatInterval;
  late bool _reminderEnabled;
  late int _reminderMinutes;
  late int _allDayDaysBefore;
  late TimeOfDay _allDayClock;
  String? _error;
  bool _timeFieldsChanged = false;

  @override
  void initState() {
    super.initState();
    final source = widget.initialTime;
    _kind = source.scheduleKind;
    _mode = source.mode;
    _timezone = source.timezone;
    DateTime wall(DateTime? value) {
      if (value == null) return DateTime.now();
      return source.mode == TaskTimeMode.fixed
          ? _domain.utcToWall(value, source.timezone)
          : value;
    }

    final start = wall(source.startTime ?? source.endTime);
    final end = wall(source.endTime ?? source.startTime);
    _startDate = start;
    _endDate = end;
    _startClock = TimeOfDay.fromDateTime(start);
    _endClock = TimeOfDay.fromDateTime(end);
    _repeatType = widget.initialRepeat.type;
    _repeatInterval = widget.initialRepeat.interval;
    _reminderEnabled = widget.notificationEnabled;
    _reminderMinutes = widget.reminderOffsets.firstOrNull ?? 0;
    final allDay = widget.allDayReminders.firstOrNull ?? AllDayReminder();
    _allDayDaysBefore = allDay.daysBefore;
    _allDayClock = TimeOfDay(hour: allDay.hour, minute: allDay.minute);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('日期与时间'),
    content: SizedBox(
      width: double.maxFinite,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<TaskScheduleKind>(
              segments: const [
                ButtonSegment(
                  value: TaskScheduleKind.unscheduled,
                  label: Text('无排期'),
                ),
                ButtonSegment(
                  value: TaskScheduleKind.deadline,
                  label: Text('截止'),
                ),
                ButtonSegment(
                  value: TaskScheduleKind.range,
                  label: Text('时间段'),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (value) => setState(() {
                _kind = value.first;
                if (_kind == TaskScheduleKind.unscheduled) {
                  _reminderEnabled = false;
                }
              }),
            ),
            const SizedBox(height: 12),
            SegmentedButton<TaskTimeMode>(
              segments: const [
                ButtonSegment(value: TaskTimeMode.fixed, label: Text('固定')),
                ButtonSegment(value: TaskTimeMode.floating, label: Text('浮动')),
                ButtonSegment(value: TaskTimeMode.allDay, label: Text('全天')),
              ],
              selected: {_mode},
              onSelectionChanged: (value) =>
                  setState(() => _mode = value.first),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('任务时区'),
              subtitle: Text(_timezone),
              trailing: const Icon(Icons.search),
              onTap: _chooseTimezone,
            ),
            if (_kind != TaskScheduleKind.unscheduled) ...[
              if (_kind == TaskScheduleKind.range)
                _dateTimeRow('开始', true)
              else
                _dateTimeRow('截止', false),
              if (_kind == TaskScheduleKind.range) _dateTimeRow('结束', false),
              DropdownButtonFormField<RepeatType>(
                initialValue: _repeatType,
                decoration: const InputDecoration(labelText: '重复'),
                items: RepeatType.values
                    .map(
                      (type) => DropdownMenuItem(
                        value: type,
                        child: Text(_repeatName(type)),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _repeatType = value!),
              ),
              if (_repeatType != RepeatType.none &&
                  _repeatType != RepeatType.ebbinghaus &&
                  _repeatType != RepeatType.workday)
                TextFormField(
                  initialValue: '$_repeatInterval',
                  decoration: const InputDecoration(labelText: '重复间隔'),
                  keyboardType: TextInputType.number,
                  onChanged: (value) =>
                      _repeatInterval = int.tryParse(value) ?? 1,
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('启用提醒'),
                value: _reminderEnabled,
                onChanged: (value) => setState(() => _reminderEnabled = value),
              ),
              if (_reminderEnabled && _mode != TaskTimeMode.allDay)
                TextFormField(
                  initialValue: '$_reminderMinutes',
                  decoration: const InputDecoration(labelText: '提前分钟数'),
                  keyboardType: TextInputType.number,
                  onChanged: (value) =>
                      _reminderMinutes = int.tryParse(value) ?? 0,
                ),
              if (_reminderEnabled && _mode == TaskTimeMode.allDay) ...[
                TextFormField(
                  initialValue: '$_allDayDaysBefore',
                  decoration: const InputDecoration(labelText: '提前天数'),
                  keyboardType: TextInputType.number,
                  onChanged: (value) =>
                      _allDayDaysBefore = int.tryParse(value) ?? 0,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('当地提醒时刻'),
                  trailing: Text(_allDayClock.format(context)),
                  onTap: () async {
                    final value = await showTimePicker(
                      context: context,
                      initialTime: _allDayClock,
                    );
                    if (value != null) setState(() => _allDayClock = value);
                  },
                ),
              ],
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(onPressed: _save, child: const Text('保存')),
    ],
  );

  Widget _dateTimeRow(String label, bool start) {
    final date = start ? _startDate : _endDate;
    final clock = start ? _startClock : _endClock;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
      ),
      trailing: _mode == TaskTimeMode.allDay
          ? null
          : Text(clock.format(context)),
      onTap: () async {
        final pickedDate = await showDatePicker(
          context: context,
          initialDate: date,
          firstDate: DateTime(1970),
          lastDate: DateTime(2200),
        );
        if (!mounted || pickedDate == null) return;
        var pickedClock = clock;
        if (_mode != TaskTimeMode.allDay) {
          final value = await showTimePicker(
            context: context,
            initialTime: clock,
          );
          if (value == null) return;
          pickedClock = value;
        }
        setState(() {
          _timeFieldsChanged = true;
          if (start) {
            _startDate = pickedDate;
            _startClock = pickedClock;
          } else {
            _endDate = pickedDate;
            _endClock = pickedClock;
          }
        });
      },
    );
  }

  Future<void> _chooseTimezone() async {
    final value = await showSearch<String>(
      context: context,
      delegate: _TimezoneSearchDelegate(_domain.timezoneNames),
    );
    if (value != null) setState(() => _timezone = value);
  }

  Future<void> _save() async {
    try {
      DateTime wall(DateTime date, TimeOfDay time) => DateTime.utc(
        date.year,
        date.month,
        date.day,
        _mode == TaskTimeMode.allDay ? 0 : time.hour,
        _mode == TaskTimeMode.allDay ? 0 : time.minute,
      );
      final startWall = wall(_startDate, _startClock);
      final endWall = wall(_endDate, _endClock);
      Future<DateTime> resolve(DateTime value) async {
        if (_mode != TaskTimeMode.fixed) return value;
        final resolution = _domain.resolveLocal(value, _timezone);
        if (resolution.kind == LocalTimeResolutionKind.nonexistent) {
          throw const TaskTimeDomainException('该当地时刻因夏令时跳变而不存在，请选择其他时间');
        }
        if (resolution.kind == LocalTimeResolutionKind.ambiguous) {
          final offset = await showDialog<int>(
            context: context,
            builder: (context) => SimpleDialog(
              title: const Text('选择 UTC 偏移'),
              children: resolution.candidates
                  .map(
                    (item) => SimpleDialogOption(
                      onPressed: () =>
                          Navigator.pop(context, item.offset.inMinutes),
                      child: Text(_offsetLabel(item.offset)),
                    ),
                  )
                  .toList(),
            ),
          );
          if (offset == null)
            throw const TaskTimeDomainException('必须选择 UTC 偏移');
          return _domain.localToUtc(
            value,
            _timezone,
            preferredUtcOffsetMinutes: offset,
          );
        }
        return resolution.candidates.single.utc;
      }

      DateTime? start;
      DateTime? end;
      final preserveFixedInstants =
          widget.initialTime.mode == TaskTimeMode.fixed &&
          _mode == TaskTimeMode.fixed &&
          _kind == widget.initialTime.scheduleKind &&
          !_timeFieldsChanged;
      if (preserveFixedInstants) {
        start = widget.initialTime.startTime;
        end = widget.initialTime.endTime;
      } else if (_kind == TaskScheduleKind.deadline) {
        end = await resolve(endWall);
      } else if (_kind == TaskScheduleKind.range) {
        start = await resolve(startWall);
        end = await resolve(endWall);
      }
      final time = TaskTime(
        startTime: start,
        endTime: end,
        timezone: _timezone,
        isAllDay: _mode == TaskTimeMode.allDay,
        isFloating: _mode == TaskTimeMode.floating,
      );
      if (!mounted) return;
      Navigator.pop(
        context,
        TaskScheduleEditResult(
          time: time,
          repeat: _repeatPattern(),
          notificationEnabled: _reminderEnabled,
          reminderOffsets: _reminderEnabled && _mode != TaskTimeMode.allDay
              ? [_reminderMinutes]
              : const [],
          allDayReminders: _reminderEnabled && _mode == TaskTimeMode.allDay
              ? [
                  AllDayReminder(
                    daysBefore: _allDayDaysBefore,
                    hour: _allDayClock.hour,
                    minute: _allDayClock.minute,
                  ),
                ]
              : const [],
        ),
      );
    } catch (error) {
      setState(() => _error = error.toString());
    }
  }

  RepeatPattern _repeatPattern() => switch (_repeatType) {
    RepeatType.none => const RepeatPattern.none(),
    RepeatType.minutely => RepeatPattern.minutely(_repeatInterval),
    RepeatType.hourly => RepeatPattern.hourly(_repeatInterval),
    RepeatType.daily => RepeatPattern.daily(_repeatInterval),
    RepeatType.weekly => RepeatPattern.weekly([
      _startDate.weekday,
    ], _repeatInterval),
    RepeatType.monthly => RepeatPattern.monthly(
      _startDate.day,
      _repeatInterval,
    ),
    RepeatType.yearly => RepeatPattern.yearly(
      _startDate.month,
      _startDate.day,
      _repeatInterval,
    ),
    RepeatType.ebbinghaus => const RepeatPattern.ebbinghaus(),
    RepeatType.workday => const RepeatPattern.workday(),
  };

  static String _repeatName(RepeatType type) => switch (type) {
    RepeatType.none => '无',
    RepeatType.minutely => '分钟',
    RepeatType.hourly => '小时',
    RepeatType.daily => '天',
    RepeatType.weekly => '周',
    RepeatType.monthly => '月',
    RepeatType.yearly => '年',
    RepeatType.ebbinghaus => '艾宾浩斯',
    RepeatType.workday => '工作日',
  };

  static String _offsetLabel(Duration offset) {
    final sign = offset.isNegative ? '-' : '+';
    final minutes = offset.inMinutes.abs();
    return 'UTC$sign${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
  }
}

class _TimezoneSearchDelegate extends SearchDelegate<String> {
  _TimezoneSearchDelegate(this.timezones);
  final List<String> timezones;
  final TaskTimeDomain _domain = TaskTimeDomain();

  @override
  List<Widget>? buildActions(BuildContext context) => [
    IconButton(onPressed: () => query = '', icon: const Icon(Icons.clear)),
  ];
  @override
  Widget? buildLeading(BuildContext context) => IconButton(
    onPressed: () => close(context, ''),
    icon: const Icon(Icons.arrow_back),
  );
  @override
  Widget buildResults(BuildContext context) => _list();
  @override
  Widget buildSuggestions(BuildContext context) => _list();

  Widget _list() {
    final values = timezones
        .where((item) => item.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return ListView.builder(
      itemCount: values.length,
      itemBuilder: (context, index) => ListTile(
        title: Text(values[index]),
        subtitle: Text(
          _TaskScheduleEditorState._offsetLabel(
            _domain.timezoneOffsetAt(values[index], DateTime.now()),
          ),
        ),
        onTap: () => close(context, values[index]),
      ),
    );
  }
}
