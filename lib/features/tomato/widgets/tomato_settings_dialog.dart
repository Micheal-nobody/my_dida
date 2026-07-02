import 'package:flutter/material.dart';
import 'package:my_dida/core/themes/theme_provider.dart';
import 'package:my_dida/features/tomato/providers/tomato_provider.dart';

class TomatoSettingsDialog extends StatefulWidget {
  final TomatoProvider provider;

  const TomatoSettingsDialog({super.key, required this.provider});

  static Future<void> show(BuildContext context, TomatoProvider provider) {
    return showDialog(
      context: context,
      builder: (context) => TomatoSettingsDialog(provider: provider),
    );
  }

  @override
  State<TomatoSettingsDialog> createState() => _TomatoSettingsDialogState();
}

class _TomatoSettingsDialogState extends State<TomatoSettingsDialog> {
  late int _focusVal;
  late int _shortVal;
  late int _longVal;
  late int _intervalVal;
  late bool _autoBreakVal;
  late bool _autoFocusVal;
  late bool _autoCompVal;

  @override
  void initState() {
    super.initState();
    _focusVal = widget.provider.focusMinutes;
    _shortVal = widget.provider.shortBreakMinutes;
    _longVal = widget.provider.longBreakMinutes;
    _intervalVal = widget.provider.longBreakInterval;
    _autoBreakVal = widget.provider.autoStartBreak;
    _autoFocusVal = widget.provider.autoStartFocus;
    _autoCompVal = widget.provider.autoCompletedTask;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('番茄偏好设置'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSlider(
              context,
              '专注时长',
              _focusVal,
              5,
              60,
              (val) => setState(() => _focusVal = val.round()),
              '分钟',
            ),
            _buildSlider(
              context,
              '短休时长',
              _shortVal,
              1,
              20,
              (val) => setState(() => _shortVal = val.round()),
              '分钟',
            ),
            _buildSlider(
              context,
              '长休时长',
              _longVal,
              5,
              45,
              (val) => setState(() => _longVal = val.round()),
              '分钟',
            ),
            _buildSlider(
              context,
              '长休间隔',
              _intervalVal,
              2,
              8,
              (val) => setState(() => _intervalVal = val.round()),
              '个番茄',
            ),
            SwitchListTile(
              title: const Text('自动开始休息', style: TextStyle(fontSize: 14)),
              value: _autoBreakVal,
              dense: true,
              onChanged: (val) => setState(() => _autoBreakVal = val),
            ),
            SwitchListTile(
              title: const Text('自动开始下轮专注', style: TextStyle(fontSize: 14)),
              value: _autoFocusVal,
              dense: true,
              onChanged: (val) => setState(() => _autoFocusVal = val),
            ),
            SwitchListTile(
              title: const Text('自动完成关联任务', style: TextStyle(fontSize: 14)),
              value: _autoCompVal,
              dense: true,
              onChanged: (val) => setState(() => _autoCompVal = val),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () {
            widget.provider.updateSettings(
              focusMin: _focusVal,
              shortMin: _shortVal,
              longMin: _longVal,
              interval: _intervalVal,
              autoBreak: _autoBreakVal,
              autoFocus: _autoFocusVal,
              autoComp: _autoCompVal,
            );
            Navigator.of(context).pop();
          },
          child: const Text('确定'),
        ),
      ],
    );
  }

  Widget _buildSlider(
    BuildContext context,
    String label,
    int currentValue,
    double min,
    double max,
    ValueChanged<double> onChanged,
    String unit,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            Text(
              '$currentValue $unit',
              style: TextStyle(
                fontSize: 14,
                color: context.theme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      Slider(
        activeColor: context.theme.primary,
        inactiveColor: context.theme.primary.withValues(alpha: 0.2),
        value: currentValue.toDouble(),
        min: min,
        max: max,
        divisions: (max - min).toInt(),
        onChanged: onChanged,
      ),
    ],
  );
}
