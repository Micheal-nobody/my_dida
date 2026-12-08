import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/pages/pomodoro_add_record_page.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:provider/provider.dart';

class PomodoroPresetDetailPage extends StatefulWidget {
  const PomodoroPresetDetailPage({super.key, required this.pomodoro});

  final Pomodoro pomodoro;

  // 从根 Navigator 推入，从底部滑入并铺满全屏（覆盖底部导航栏），返回时向下滑出
  static Future<void> open(BuildContext context, Pomodoro pomodoro) {
    return Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        reverseTransitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (context, animation, secondaryAnimation) =>
            PomodoroPresetDetailPage(pomodoro: pomodoro),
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
  State<PomodoroPresetDetailPage> createState() =>
      _PomodoroPresetDetailPageState();
}

class _PomodoroPresetDetailPageState extends State<PomodoroPresetDetailPage> {
  static const int _maxWeeksBack = 520; // 最多回看约 10 年的历史周

  List<PomodoroRecord> _records = const [];
  bool _loading = true;
  late final PageController _weekController;
  int _weekPage = _maxWeeksBack; // 最后一页为当前周

  @override
  void initState() {
    super.initState();
    _weekController = PageController(initialPage: _maxWeeksBack);
    unawaited(_loadRecords());
  }

  @override
  void dispose() {
    _weekController.dispose();
    super.dispose();
  }

  // 当前自然周的周一
  DateTime get _currentWeekStart {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.subtract(Duration(days: today.weekday - 1));
  }

  // 分页序号对应的周起始日（周一）
  DateTime _weekStartForPage(int page) =>
      _currentWeekStart.add(Duration(days: 7 * (page - _maxWeeksBack)));

  // 加载该预设的已完成记录
  Future<void> _loadRecords() async {
    final provider = context.read<PomodoroProvider>();
    final records = await provider.getPomodoroRecords(widget.pomodoro.id);
    if (!mounted) return;
    setState(() {
      _records = records.where((record) => record.isCompleted).toList();
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: colorScheme.surface,
        iconTheme: IconThemeData(color: colorScheme.onSurface),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildHeaderCard(colorScheme),
                const SizedBox(height: 16),
                _buildWeekChartCard(colorScheme),
                const SizedBox(height: 16),
                _buildHistoryCard(colorScheme),
              ],
            ),
    );
  }

  // 头部：预设信息、三列统计与操作按钮
  Widget _buildHeaderCard(ColorScheme colorScheme) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final focusDays = _records
        .map(
          (record) => DateTime(
            record.startTime.year,
            record.startTime.month,
            record.startTime.day,
          ),
        )
        .toSet()
        .length;

    final todayMinutes = _records
        .where((record) {
          final date = DateTime(
            record.startTime.year,
            record.startTime.month,
            record.startTime.day,
          );
          return date == today;
        })
        .fold(0, (sum, record) => sum + record.durationMinutes);

    final totalMinutes = _records.fold(
      0,
      (sum, record) => sum + record.durationMinutes,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: context.semanticColors.success.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.sentiment_satisfied_alt_rounded,
                  color: context.semanticColors.success,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.pomodoro.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '番茄计时 ${widget.pomodoro.focusMinutes}m',
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _buildStatItem(colorScheme, '$focusDays', '专注天数'),
              _buildStatItem(colorScheme, _formatMinutes(todayMinutes), '今日时长'),
              _buildStatItem(colorScheme, _formatMinutes(totalMinutes), '总时长'),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _handleAddRecord,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('添加记录'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _handleStartFocus,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colorScheme.primary,
                    foregroundColor: colorScheme.onPrimary,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: const Text('开始专注'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 单列统计项
  Widget _buildStatItem(ColorScheme colorScheme, String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  // 周柱状图：可左右滑动切换周，展示所选周的累计时长与星期柱状图
  Widget _buildWeekChartCard(ColorScheme colorScheme) {
    final weekStart = _weekStartForPage(_weekPage);
    final weekEnd = weekStart.add(const Duration(days: 6));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _formatMinutes(_minutesInWeek(weekStart)),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${weekStart.month}月${weekStart.day}日 - ${weekEnd.month}月${weekEnd.day}日',
            style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 160,
            child: PageView.builder(
              controller: _weekController,
              // 仅过去周 + 当前周，禁止滑到未来周
              itemCount: _maxWeeksBack + 1,
              onPageChanged: (page) => setState(() => _weekPage = page),
              itemBuilder: (context, page) =>
                  _buildWeekChartBody(colorScheme, _weekStartForPage(page)),
            ),
          ),
        ],
      ),
    );
  }

  // 某一周的柱状图内容：纵轴刻度、7 根柱、峰值参考线与星期标签
  Widget _buildWeekChartBody(ColorScheme colorScheme, DateTime weekStart) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isCurrentWeek = weekStart == _currentWeekStart;

    final dayMinutes = List<int>.filled(7, 0);
    for (final record in _records) {
      final date = DateTime(
        record.startTime.year,
        record.startTime.month,
        record.startTime.day,
      );
      final index = date.difference(weekStart).inDays;
      if (index >= 0 && index < 7) {
        dayMinutes[index] += record.durationMinutes;
      }
    }

    final peak = dayMinutes.fold<int>(
      0,
      (maxValue, value) => value > maxValue ? value : maxValue,
    );
    // 纵轴上限：向上取整到 120 分钟的倍数，最少 120 分钟
    final axisMax = peak <= 0 ? 120 : ((peak + 119) ~/ 120) * 120;

    const chartHeight = 132.0;
    const barAreaHeight = 96.0;
    const weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];
    final peakY = chartHeight - (peak / axisMax) * barAreaHeight;

    // 纵轴刻度：每 120 分钟一档
    final axisLabels = <Widget>[];
    for (var value = 0; value <= axisMax; value += 120) {
      final top = (chartHeight - (value / axisMax) * barAreaHeight - 6).clamp(
        0.0,
        chartHeight - 12,
      );
      axisLabels.add(
        Positioned(
          right: 0,
          top: top,
          child: Text(
            value == 0 ? '0m' : '${value ~/ 60}h',
            style: TextStyle(fontSize: 9, color: colorScheme.onSurfaceVariant),
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 28,
          height: chartHeight,
          child: Stack(children: axisLabels),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            children: [
              SizedBox(
                height: chartHeight,
                child: Stack(
                  children: [
                    // 柱子
                    Positioned.fill(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(7, (index) {
                          final minutes = dayMinutes[index];
                          final barHeight = minutes <= 0
                              ? 4.0
                              : (minutes / axisMax * barAreaHeight).clamp(
                                  6.0,
                                  barAreaHeight,
                                );
                          return Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (minutes > 0)
                                  Text(
                                    '$minutes',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                const SizedBox(height: 2),
                                Container(
                                  width: 14,
                                  height: barHeight,
                                  decoration: BoxDecoration(
                                    color: minutes > 0
                                        ? colorScheme.primary
                                        : colorScheme.surfaceContainerHighest,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                    // 峰值参考线
                    if (peak > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: peakY,
                        child: Container(height: 1, color: Colors.redAccent),
                      ),
                    // 峰值标注
                    if (peak > 0)
                      Positioned(
                        right: 0,
                        top: (peakY - 14).clamp(0.0, chartHeight - 14),
                        child: Text(
                          _formatMinutes(peak),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: List.generate(7, (index) {
                  final isToday =
                      isCurrentWeek &&
                      weekStart.add(Duration(days: index)) == today;
                  return Expanded(
                    child: Text(
                      weekdayLabels[index],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: isToday
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 统计某一周的已完成专注分钟数
  int _minutesInWeek(DateTime weekStart) {
    final weekEnd = weekStart.add(const Duration(days: 7));
    var total = 0;
    for (final record in _records) {
      if (!record.startTime.isBefore(weekStart) &&
          record.startTime.isBefore(weekEnd)) {
        total += record.durationMinutes;
      }
    }
    return total;
  }

  // 历史记录：按所选周筛选，按日期倒序分组
  Widget _buildHistoryCard(ColorScheme colorScheme) {
    final weekStart = _weekStartForPage(_weekPage);
    final weekEnd = weekStart.add(const Duration(days: 7));
    final weekRecords = _records
        .where(
          (record) =>
              !record.startTime.isBefore(weekStart) &&
              record.startTime.isBefore(weekEnd),
        )
        .toList();

    if (weekRecords.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: Text(
              '暂无专注记录',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      );
    }

    // 记录已按开始时间倒序，分组后仍按日期倒序
    final groups = <DateTime, List<PomodoroRecord>>{};
    for (final record in weekRecords) {
      final date = DateTime(
        record.startTime.year,
        record.startTime.month,
        record.startTime.day,
      );
      groups.putIfAbsent(date, () => []).add(record);
    }
    final groupEntries = groups.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));

    final groupWidgets = <Widget>[];
    for (final entry in groupEntries) {
      groupWidgets.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${entry.key.month}月${entry.key.day}日',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            ...List.generate(
              entry.value.length,
              (index) => Padding(
                padding: EdgeInsets.only(top: index == 0 ? 0 : 10),
                child: _buildRecordRow(colorScheme, entry.value[index]),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < groupWidgets.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            groupWidgets[i],
          ],
        ],
      ),
    );
  }

  // 单条历史记录
  Widget _buildRecordRow(ColorScheme colorScheme, PomodoroRecord record) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: colorScheme.primary.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.sentiment_satisfied_alt_rounded,
            color: colorScheme.primary,
            size: 14,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            '${_formatTime(record.startTime)} - ${_formatTime(record.endTime)}',
            style: TextStyle(fontSize: 13, color: colorScheme.onSurface),
          ),
        ),
        Text(
          '${record.durationMinutes}m',
          style: TextStyle(fontSize: 13, color: colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  // 添加记录：保存成功后刷新页面数据
  Future<void> _handleAddRecord() async {
    final saved = await PomodoroAddRecordPage.open(context, widget.pomodoro);
    if (saved == true && mounted) {
      await _loadRecords();
    }
  }

  // 开始专注：激活当前预设、启动计时并打开全屏计时页
  void _handleStartFocus() {
    context.read<PomodoroProvider>()
      ..setActivePomodoro(widget.pomodoro)
      ..start();
    context.push('/pomodoro/timer');
  }

  // 分钟格式化：0m / Nm / Nh Mm
  String _formatMinutes(int minutes) {
    if (minutes <= 0) return '0m';
    if (minutes < 60) return '${minutes}m';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    return '${hours}h ${remaining}m';
  }

  // 时间格式化：HH:mm
  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
