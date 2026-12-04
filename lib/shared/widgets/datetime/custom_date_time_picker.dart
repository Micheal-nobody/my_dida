import 'package:flutter/material.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/shared/widgets/datetime/calendar_widget.dart';

class CustomDateTimePickerValue {
  const CustomDateTimePickerValue({
    this.selectedDate,
    this.startTime,
    this.rrule = const RepeatPattern.none(),
    this.isTimeOnlyDate = false,
    this.reminderOffsets = const [],
    this.notificationEnabled = false,
  });

  factory CustomDateTimePickerValue.cleared() =>
      const CustomDateTimePickerValue();

  static const Object _sentinel = Object();

  final DateTime? selectedDate;
  final TimeOfDay? startTime;
  final RepeatPattern rrule;
  final bool isTimeOnlyDate;
  final List<int> reminderOffsets;
  final bool notificationEnabled;

  CustomDateTimePickerValue copyWith({
    Object? selectedDate = _sentinel,
    Object? startTime = _sentinel,
    Object? rrule = _sentinel,
    bool? isTimeOnlyDate,
    List<int>? reminderOffsets,
    bool? notificationEnabled,
  }) => CustomDateTimePickerValue(
    selectedDate: identical(selectedDate, _sentinel)
        ? this.selectedDate
        : selectedDate as DateTime?,
    startTime: identical(startTime, _sentinel)
        ? this.startTime
        : startTime as TimeOfDay?,
    rrule: identical(rrule, _sentinel) ? this.rrule : rrule as RepeatPattern,
    isTimeOnlyDate: isTimeOnlyDate ?? this.isTimeOnlyDate,
    reminderOffsets: reminderOffsets ?? this.reminderOffsets,
    notificationEnabled: notificationEnabled ?? this.notificationEnabled,
  );
}

class CustomDateTimePickerModal {
  static Future<CustomDateTimePickerValue?> show({
    required BuildContext context,
    required CustomDateTimePickerValue initialValue,
  }) => showModalBottomSheet<CustomDateTimePickerValue>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: CustomDateTimePicker(initialValue: initialValue),
    ),
  );
}

class CustomDateTimePicker extends StatefulWidget {
  const CustomDateTimePicker({required this.initialValue, super.key});

  final CustomDateTimePickerValue initialValue;

  @override
  State<CustomDateTimePicker> createState() => _CustomDateTimePickerState();
}

class _CustomDateTimePickerState extends State<CustomDateTimePicker> {
  late CustomDateTimePickerValue _value;

  @override
  void initState() {
    super.initState();
    _value = widget.initialValue;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: const BoxDecoration(
        color: Colors.white60,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
                const Expanded(child: Center(child: Text('日期'))),
                IconButton(
                  icon: Icon(
                    Icons.check,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  onPressed: () {
                    Navigator.pop(context, _value);
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: CalendarWidget(
                initialValue: CalendarWidgetValue(
                  selectedDate: _value.selectedDate,
                  selectedTime: _value.startTime,
                  rrule: _value.rrule,
                  isTimeOnlyDate: _value.isTimeOnlyDate,
                  reminderOffsets: _value.reminderOffsets,
                  notificationEnabled: _value.notificationEnabled,
                ),
                onChanged: (calendarValue) {
                  setState(() {
                    _value = _value.copyWith(
                      selectedDate: calendarValue.selectedDate,
                      startTime: calendarValue.selectedTime,
                      rrule: calendarValue.rrule,
                      isTimeOnlyDate: calendarValue.isTimeOnlyDate,
                      reminderOffsets: calendarValue.reminderOffsets,
                      notificationEnabled: calendarValue.notificationEnabled,
                    );
                  });
                },
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: TextButton(
                onPressed: () {
                  Navigator.pop(context, CustomDateTimePickerValue.cleared());
                },
                child: Text(
                  '清除',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
