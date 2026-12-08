import 'package:flutter/material.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/shared/widgets/datetime/custom_time_picker.dart';
import 'package:provider/provider.dart';

/// 添加专注记录页：为某个自定义番茄钟手动补录一条已完成的专注记录。
class PomodoroAddRecordPage extends StatefulWidget {
  const PomodoroAddRecordPage({super.key, required this.pomodoro});

  final Pomodoro pomodoro;

  /// 从根 Navigator 推入，从屏幕底部整页滑入并覆盖底部导航栏，返回时向下滑出；保存成功返回 true。
  static Future<bool?> open(BuildContext context, Pomodoro pomodoro) {
    return Navigator.of(context, rootNavigator: true).push<bool>(
      PageRouteBuilder<bool>(
        reverseTransitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (context, animation, secondaryAnimation) =>
            PomodoroAddRecordPage(pomodoro: pomodoro),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final position =
              Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                  reverseCurve: Curves.easeInCubic,
                ),
              );
          return SlideTransition(position: position, child: child);
        },
      ),
    );
  }

  @override
  State<PomodoroAddRecordPage> createState() => _PomodoroAddRecordPageState();
}

class _PomodoroAddRecordPageState extends State<PomodoroAddRecordPage> {
  late DateTime _startTime;
  late DateTime _endTime;

  @override
  void initState() {
    super.initState();
    // 默认结束时间为当前时间（截断到分钟），开始时间为结束时间减去预设时长。
    final now = DateTime.now();
    _endTime = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    _startTime = _endTime.subtract(
      Duration(minutes: widget.pomodoro.focusMinutes),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('添加专注记录'),
        elevation: 0,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _buildContentCard(context),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    '保存',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 内容卡片：专注任务、开始时间、结束时间三行。
  Widget _buildContentCard(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          _buildTaskRow(context),
          const Divider(height: 1),
          _buildTimeRow(
            context,
            label: '开始时间',
            time: _startTime,
            onTap: () => _pickDateTime(isStart: true),
          ),
          const Divider(height: 1),
          _buildTimeRow(
            context,
            label: '结束时间',
            time: _endTime,
            onTap: () => _pickDateTime(isStart: false),
          ),
        ],
      ),
    );
  }

  // 只读的专注任务行。
  Widget _buildTaskRow(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Text(
            '专注任务',
            style: TextStyle(fontSize: 15, color: colorScheme.onSurface),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              widget.pomodoro.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 14,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 可点击的时间行，点击后依次选择日期与时间。
  Widget _buildTimeRow(
    BuildContext context, {
    required String label,
    required DateTime time,
    required VoidCallback onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 15, color: colorScheme.onSurface),
            ),
            const Spacer(),
            Text(
              _formatDateTime(time),
              style: TextStyle(
                fontSize: 14,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  // 依次弹出日期选择器与时间选择器，选择完成后更新对应时间。
  Future<void> _pickDateTime({required bool isStart}) async {
    final current = isStart ? _startTime : _endTime;
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (!mounted || date == null) return;
    final time = await CustomTimePicker.show(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (!mounted || time == null) return;
    final result = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (isStart) {
        _startTime = result;
      } else {
        _endTime = result;
      }
    });
  }

  // 保存记录：时间为非法值时提示并中止，合法时写入并返回 true。
  Future<void> _save() async {
    if (!_endTime.isAfter(_startTime)) {
      _showSnackBar('结束时间必须晚于开始时间');
      return;
    }
    final durationMinutes = _endTime.difference(_startTime).inMinutes;
    if (durationMinutes < 1) {
      _showSnackBar('专注时长至少为 1 分钟');
      return;
    }
    final provider = context.read<PomodoroProvider>();
    await provider.addRecord(
      PomodoroRecord(
        pomodoroId: widget.pomodoro.id,
        taskName: widget.pomodoro.name,
        categoryName: '自定义番茄钟',
        startTime: _startTime,
        endTime: _endTime,
        durationMinutes: durationMinutes,
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // 格式化日期时间，例如「12月8日 09:30」。
  String _formatDateTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '${time.month}月${time.day}日 $hour:$minute';
  }
}
