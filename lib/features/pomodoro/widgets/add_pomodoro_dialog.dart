import 'package:flutter/material.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/shared/widgets/datetime/custom_time_picker.dart';

class AddPomodoroDialog extends StatefulWidget {
  final PomodoroProvider provider;
  final Pomodoro? pomodoro; // 不为 null 时为编辑模式

  const AddPomodoroDialog({
    super.key,
    required this.provider,
    this.pomodoro,
  });

  /// 新建模式
  static Future<void> show(BuildContext context, PomodoroProvider provider) {
    return showDialog(
      context: context,
      builder: (context) => AddPomodoroDialog(provider: provider),
    );
  }

  /// 编辑模式，返回是否保存成功
  static Future<bool?> edit(
    BuildContext context,
    PomodoroProvider provider,
    Pomodoro pomodoro,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AddPomodoroDialog(
        provider: provider,
        pomodoro: pomodoro,
      ),
    );
  }

  bool get _isEdit => pomodoro != null;

  @override
  State<AddPomodoroDialog> createState() => _AddPomodoroDialogState();
}

class _AddPomodoroDialogState extends State<AddPomodoroDialog> {
  late final TextEditingController _nameController;
  late int _focusVal;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.pomodoro?.name ?? '',
    );
    _focusVal = widget.pomodoro?.focusMinutes ?? 25;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  // 格式化时长显示
  String _formatDuration(int minutes) {
    if (minutes < 60) {
      return '$minutes 分钟';
    }
    final hrs = minutes ~/ 60;
    final mins = minutes % 60;
    if (mins == 0) {
      return '$hrs 小时';
    }
    return '$hrs 小时 $mins 分钟';
  }

  Future<void> _handleSave() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请输入番茄钟名称')));
      return;
    }
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    try {
      if (widget._isEdit) {
        await widget.provider.updatePomodoro(
          widget.pomodoro!.id,
          name: name,
          focusMinutes: _focusVal,
        );
        if (mounted) navigator.pop(true);
      } else {
        await widget.provider.addPomodoro(name, _focusVal);
        if (mounted) navigator.pop();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget._isEdit;
    return AlertDialog(
      title: Text(isEdit ? '编辑番茄钟' : '新建自定义番茄钟'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '番茄钟名称',
                hintText: '例如：体操 / 冥想 / 写作',
              ),
              maxLength: 20,
              autofocus: !isEdit,
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('专注时间', style: TextStyle(fontSize: 15)),
              subtitle: Text(_formatDuration(_focusVal)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 14),
              onTap: () async {
                final initialTime = TimeOfDay(
                  hour: _focusVal ~/ 60,
                  minute: _focusVal % 60,
                );
                final selectedTime = await CustomTimePicker.show(
                  context: context,
                  initialTime: initialTime,
                );
                if (selectedTime != null) {
                  final totalMinutes =
                      selectedTime.hour * 60 + selectedTime.minute;
                  setState(() {
                    _focusVal = totalMinutes.clamp(5, 120);
                  });
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _handleSave,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(isEdit ? '保存' : '确定'),
        ),
      ],
    );
  }
}
