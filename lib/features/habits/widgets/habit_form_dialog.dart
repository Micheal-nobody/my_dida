import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/icon_constants.dart';
import 'package:my_dida/core/utils/time_utils.dart';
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

/// 习惯创建/编辑统一表单对话框。
/// [habit] 为 null 时创建新习惯，非 null 时编辑该习惯。
class HabitFormDialog extends BaseFormDialog {
  const HabitFormDialog({super.key, this.habit});

  final Habit? habit;

  static void show(BuildContext context, {Habit? habit}) {
    showDialog(
      context: context,
      builder: (context) => HabitFormDialog(habit: habit),
    );
  }

  @override
  State<HabitFormDialog> createState() => _HabitFormDialogState();
}

class _HabitFormDialogState extends BaseFormDialogState<HabitFormDialog> {
  late final TextEditingController _nameController;
  String _selectedIcon = 'star';
  TimeOfDay? _selectedTime;
  CheckInType _checkInType = CheckInType.yesNo;
  CheckInContext? _initialCheckInContext;
  String _unit = '次';
  int _targetValue = 1;
  int _currentValue = 0;
  RepeatPattern _rrule = const RepeatPattern.daily();

  bool get _isEditing => widget.habit != null;

  @override
  String get dialogTitle => _isEditing ? '编辑习惯' : '创建新习惯';

  @override
  String get confirmButtonText => _isEditing ? '保存' : '创建';

  @override
  void initState() {
    super.initState();
    final habit = widget.habit;

    if (habit == null) {
      _nameController = TextEditingController();
      _selectedTime = null;
      return;
    }

    _nameController = TextEditingController(text: habit.name);
    _selectedIcon = habit.icon;

    // 如果 remindTime 为 null，则 _selectedTime 保持 null
    if (habit.remindTime == null) {
      _selectedTime = null;
    } else {
      _selectedTime = TimeOfDay.fromDateTime(habit.remindTime!);
    }

    _checkInType = habit.checkInType;

    final checkInContext = habit.checkInContext;
    _initialCheckInContext = checkInContext;
    if (checkInContext is CountCheckInContext) {
      _unit = checkInContext.unit;
      _targetValue = checkInContext.targetValue;
      _currentValue = checkInContext.currentValue;
    }

    _rrule = habit.rrule;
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
            // 仅创建模式在切换类型时重置目标值/单位，编辑模式保留原值
            if (!_isEditing) {
              if (_checkInType == CheckInType.yesNo) {
                _targetValue = 1;
              } else {
                _unit = '次';
                _targetValue = 1;
              }
            }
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
        onClear: () {
          setState(() {
            _selectedTime = null;
          });
        },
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
    ],
  );

  Future<void> _selectTime() async {
    final selectedTime = await CustomTimePicker.show(
      context: context,
      initialTime: _selectedTime ?? TimeOfDay.now(),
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
    final original = widget.habit;

    if (original == null) {
      final habit = Habit(
        name: _nameController.text.trim(),
        icon: _selectedIcon,
        remindTime: _selectedTime == null
            ? null
            : DateTimeUtils.createDateTime(now, _selectedTime!),
        startDate: now,
        totalCheckInCount: 0,
        longestContinuousCheckInDays: 0,
        rrule: _rrule,
      )..checkInContext = _buildCheckInContext();

      await habitCommands.addHabit(habit);
      return;
    }

    final updatedHabit =
        Habit(
            name: _nameController.text.trim(),
            icon: _selectedIcon,
            remindTime: _selectedTime == null
                ? null
                : DateTimeUtils.createDateTime(now, _selectedTime!),
            startDate: original.startDate,
            totalCheckInCount: original.totalCheckInCount,
            longestContinuousCheckInDays: original.longestContinuousCheckInDays,
            rrule: _rrule,
          )
          ..id = original.id
          ..checkInContext = _buildCheckInContext();

    await habitCommands.updateHabit(updatedHabit);
    showSuccess('习惯"${updatedHabit.name}"更新成功！');
  }

  /// 创建时从零开始；编辑时尽量保留原有打卡进度。
  CheckInContext _buildCheckInContext() {
    final initial = _initialCheckInContext;
    if (_checkInType == CheckInType.count) {
      return CountCheckInContext(
        targetValue: _targetValue,
        currentValue: widget.habit == null
            ? 0
            : (initial is CountCheckInContext ? _currentValue : 0),
        unit: _unit,
      );
    }
    return YesNoCheckInContext(
      isCompleted: widget.habit == null
          ? false
          : (initial is YesNoCheckInContext ? initial.isCompleted : false),
    );
  }

  String? _positiveIntegerValidator(String? value) {
    final parsed = int.tryParse(value ?? '');
    return parsed == null || parsed <= 0 ? '请输入大于 0 的整数' : null;
  }

  String? _unitValidator(String? value) =>
      value == null || value.trim().isEmpty ? '请输入单位' : null;
}
