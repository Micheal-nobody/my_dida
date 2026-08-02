import 'package:flutter/material.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/shared/widgets/datetime/custom_time_picker.dart';

class AddPomodoroDialog extends StatefulWidget {
  final PomodoroProvider provider;

  const AddPomodoroDialog({super.key, required this.provider});

  static Future<void> show(BuildContext context, PomodoroProvider provider) {
    return showDialog(
      context: context,
      builder: (context) => AddPomodoroDialog(provider: provider),
    );
  }

  @override
  State<AddPomodoroDialog> createState() => _AddPomodoroDialogState();
}

class _AddPomodoroDialogState extends State<AddPomodoroDialog> {
  final _nameController = TextEditingController();
  int _focusVal = 25;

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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('新建自定义番茄钟'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '请输入番茄钟名称',
                hintText: '例如：体操 / 冥想 / 写作',
              ),
              maxLength: 20,
              autofocus: true,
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () async {
            final name = _nameController.text.trim();
            if (name.isEmpty) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('请输入番茄钟名称')));
              return;
            }
            await widget.provider.addPomodoro(name, _focusVal);
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          },
          child: const Text('确定'),
        ),
      ],
    );
  }
}
