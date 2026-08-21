import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/icon_constants.dart';
import 'package:my_dida/core/utils/time_utils.dart';
import 'package:my_dida/core/validators/form_validators.dart';
import 'package:my_dida/features/habits/models/check_in_policy.dart';
import 'package:my_dida/features/habits/models/habit.dart';
import 'package:my_dida/features/habits/services/habit_command_service.dart';
import 'package:my_dida/features/tasks/models/repeat_pattern.dart';
import 'package:my_dida/shared/widgets/base_form_dialog.dart';
import 'package:my_dida/shared/widgets/common_widgets.dart';
import 'package:my_dida/shared/widgets/datetime/custom_repeat_picker.dart';
import 'package:my_dida/shared/widgets/datetime/custom_time_picker.dart';
import 'package:my_dida/shared/widgets/datetime/repeat_picker_utils.dart';
import 'package:provider/provider.dart';

class EditHabitDialog extends BaseFormDialog {
  const EditHabitDialog({required this.habit, super.key});

  final Habit habit;

  static void show(BuildContext context, Habit habit) {
    showDialog(
      context: context,
      builder: (context) => EditHabitDialog(habit: habit),
    );
  }

  @override
  State<EditHabitDialog> createState() => _EditHabitDialogState();
}

class _EditHabitDialogState extends BaseFormDialogState<EditHabitDialog> {
  late TextEditingController _nameController;
  late String _selectedIcon;
  late TimeOfDay _selectedTime;
  late CheckInType _checkInType;
  late final CheckInContext _initialCheckInContext;
  String _unit = '次';
  int _targetValue = 1;
  int _currentValue = 0;
  late RepeatPattern _rrule;

  @override
  String get dialogTitle => '编辑习惯';

  @override
  String get confirmButtonText => '保存';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.habit.name);
    _selectedIcon = widget.habit.icon;

    // 如果 remindTime 的时间部分全为 0，则初始化为当前北京时间，否则使用 remindTime
    if (widget.habit.remindTime.hour == 0 &&
        widget.habit.remindTime.minute == 0) {
      final now = DateTime.now().toBeijingTime;
      _selectedTime = TimeOfDay(hour: now.hour, minute: now.minute);
    } else {
      _selectedTime = TimeOfDay.fromDateTime(widget.habit.remindTime);
    }

    _checkInType = widget.habit.checkInType;

    final checkInContext = widget.habit.checkInContext;
    _initialCheckInContext = checkInContext;
    if (checkInContext is CountCheckInContext) {
      _unit = checkInContext.unit;
      _targetValue = checkInContext.targetValue;
      _currentValue = checkInContext.currentValue;
    }

    _rrule = widget.habit.rrule;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget buildFormContent(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      // 习惯名称
      CommonWidgets.buildTextFormField(
        controller: _nameController,
        labelText: '习惯名称',
        validator: FormValidators.name,
      ),
      CommonWidgets.buildSpacing(),

      // 图标选择
      const Text('选择图标', style: TextStyle(fontSize: 16)),
      CommonWidgets.buildSpacing(height: 8),
      CommonWidgets.buildIconSelector(
        icons: IconConstants.habitIcons,
        selectedIcon: _selectedIcon,
        onIconSelected: (icon) {
          setState(() {
            _selectedIcon = icon;
          });
        },
      ),
      CommonWidgets.buildSpacing(),

      // 习惯类型
      DropdownButtonFormField<CheckInType>(
        initialValue: _checkInType,
        decoration: const InputDecoration(labelText: '习惯类型'),
        items: const [
          DropdownMenuItem(value: CheckInType.yesNo, child: Text('是/否打卡')),
          DropdownMenuItem(value: CheckInType.count, child: Text('数值打卡')),
        ],
        onChanged: (val) {
          if (val == null) return;
          setState(() {
            _checkInType = val;
          });
        },
      ),
      CommonWidgets.buildSpacing(),

      if (_checkInType == CheckInType.count) ...[
        Row(
          children: [
            Expanded(
              child: TextFormField(
                initialValue: _targetValue.toString(),
                decoration: const InputDecoration(labelText: '目标数值'),
                keyboardType: TextInputType.number,
                validator: _positiveIntegerValidator,
                onChanged: (val) {
                  final parsed = int.tryParse(val);
                  if (parsed != null) setState(() => _targetValue = parsed);
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextFormField(
                initialValue: _unit,
                decoration: const InputDecoration(labelText: '单位 (如: 毫升、页)'),
                validator: _unitValidator,
                onChanged: (val) {
                  setState(() {
                    if (val.isNotEmpty) _unit = val;
                  });
                },
              ),
            ),
          ],
        ),
        CommonWidgets.buildSpacing(),
      ],

      // 提醒时间
      CommonWidgets.buildTimeSelector(
        selectedTime: _selectedTime,
        onTap: _selectTime,
        label: '提醒时间',
      ),
      CommonWidgets.buildSpacing(),

      // 重复频次
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('重复频次', style: TextStyle(fontSize: 15)),
        subtitle: Text(_rrule.toReadableString(DateTime.now())),
        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
        onTap: () async {
          final selection = await CustomRepeatPicker.show(
            context: context,
            selectedRepeat: rruleToSelection(_rrule),
            baseDate: DateTime.now(),
          );
          if (selection != null) {
            setState(() {
              _rrule = mapSelectionToRepeatPattern(selection, DateTime.now());
            });
          }
        },
      ),
      CommonWidgets.buildSpacing(),
    ],
  );

  Future<void> _selectTime() async {
    final selectedTime = await CustomTimePicker.show(
      context: context,
      initialTime: _selectedTime,
    );
    if (selectedTime == null) {
      return;
    }
    setState(() {
      _selectedTime = selectedTime;
    });
  }

  @override
  Future<void> onConfirm() async {
    final habitCommands = Provider.of<HabitCommandService>(
      context,
      listen: false,
    );
    final now = DateTime.now();

    // Create updated habit with same id
    CheckInContext checkInContext;
    if (_checkInType == CheckInType.count) {
      final keepsCountProgress = _initialCheckInContext is CountCheckInContext;
      checkInContext = CountCheckInContext(
        targetValue: _targetValue,
        currentValue: keepsCountProgress ? _currentValue : 0,
        unit: _unit,
      );
    } else {
      checkInContext = YesNoCheckInContext(
        isCompleted: _initialCheckInContext is YesNoCheckInContext
            ? _initialCheckInContext.isCompleted
            : false,
      );
    }

    final updatedHabit =
        Habit(
            name: _nameController.text.trim(),
            icon: _selectedIcon,
            remindTime: DateTimeUtils.createDateTime(now, _selectedTime),
            startDate: widget.habit.startDate,
            totalCheckInCount: widget.habit.totalCheckInCount,
            longestContinuousCheckInDays:
                widget.habit.longestContinuousCheckInDays,
            rrule: _rrule,
          )
          ..id = widget.habit.id
          ..checkInContext = checkInContext;

    await habitCommands.updateHabit(updatedHabit);
    showSuccess('习惯"${updatedHabit.name}"更新成功！');
  }

  String? _positiveIntegerValidator(String? value) {
    final parsed = int.tryParse(value ?? '');
    return parsed == null || parsed <= 0 ? '请输入大于 0 的整数' : null;
  }

  String? _unitValidator(String? value) =>
      value == null || value.trim().isEmpty ? '请输入单位' : null;
}
