import 'package:flutter/material.dart';
import 'package:my_dida/core/themes/extensions/app_semantic_colors.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_record.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/features/pomodoro/services/pomodoro_record_stats.dart';
import 'package:my_dida/features/pomodoro/widgets/pomodoro_charts.dart';
import 'package:my_dida/features/pomodoro/widgets/pomodoro_metric_card.dart';
import 'package:my_dida/features/pomodoro/widgets/pomodoro_preset_stats_section.dart';
import 'package:my_dida/features/pomodoro/widgets/pomodoro_record_tile.dart';
import 'package:my_dida/shared/widgets/dialog_utils.dart';
import 'package:provider/provider.dart';

class PomodoroSummaryPage extends StatefulWidget {
  const PomodoroSummaryPage({super.key});

  @override
  State<PomodoroSummaryPage> createState() => _PomodoroSummaryPageState();
}

class _PomodoroSummaryPageState extends State<PomodoroSummaryPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DateTime _today = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PomodoroProvider>();

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      appBar: AppBar(
        title: const Text(
          '专注数据统计',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Theme.of(context).colorScheme.primary,
          unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
          indicatorColor: Theme.of(context).colorScheme.primary,
          tabs: const [
            Tab(text: '本日'),
            Tab(text: '本周'),
            Tab(text: '本月'),
            Tab(text: '总览'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // 1. 本日
          _buildDayView(provider),
          // 2. 本周
          _buildWeekView(provider),
          // 3. 本月
          _buildMonthView(provider),
          // 4. 总览
          _buildAllView(provider),
        ],
      ),
    );
  }

  // 本日视图
  Widget _buildDayView(PomodoroProvider provider) =>
      FutureBuilder<PomodoroPeriodSummary>(
        future: provider.getDaySummary(_today),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final summary = snapshot.data!;

          return _buildScrollContent(
            summary: summary,
            children: [
              PomodoroHourlyDistributionChart(
                hourlyMinutes: summary.hourlyMinutes,
              ),
              const SizedBox(height: 16),
              PomodoroCategoryRatioChart(categories: summary.categories),
            ],
          );
        },
      );

  // 本周视图
  Widget _buildWeekView(PomodoroProvider provider) =>
      FutureBuilder<PomodoroPeriodSummary>(
        future: provider.getWeekSummary(_today),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final summary = snapshot.data!;

          return _buildScrollContent(
            summary: summary,
            children: [
              PomodoroTrendChart(buckets: summary.dailyBuckets),
              const SizedBox(height: 16),
              PomodoroCategoryRatioChart(categories: summary.categories),
            ],
          );
        },
      );

  // 本月视图
  Widget _buildMonthView(PomodoroProvider provider) =>
      FutureBuilder<PomodoroPeriodSummary>(
        future: provider.getMonthSummary(_today),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final summary = snapshot.data!;

          return _buildScrollContent(
            summary: summary,
            children: [
              PomodoroTrendChart(buckets: summary.dailyBuckets),
              const SizedBox(height: 16),
              PomodoroCategoryRatioChart(categories: summary.categories),
            ],
          );
        },
      );

  // 总览视图
  Widget _buildAllView(PomodoroProvider provider) =>
      FutureBuilder<PomodoroPeriodSummary>(
        future: provider.getAllSummary(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final summary = snapshot.data!;

          return _buildScrollContent(
            summary: summary,
            children: [
              PomodoroCategoryRatioChart(categories: summary.categories),
            ],
          );
        },
      );

  // 通用的可滚动组件列表构建
  Widget _buildScrollContent({
    required PomodoroPeriodSummary summary,
    required List<Widget> children,
  }) {
    final records = summary.records;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 核心指标数据面板
        Row(
          children: [
            Expanded(
              child: PomodoroMetricCard(
                title: '完成番茄',
                val: '${summary.completedCount}',
                unit: '个',
                color: Theme.of(context).colorScheme.error,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PomodoroMetricCard(
                title: '专注时长',
                val: '${summary.totalMinutes}',
                unit: '分钟',
                color: context.semanticColors.warning,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PomodoroMetricCard(
                title: '番茄完成率',
                val: (summary.completionRate * 100).toStringAsFixed(0),
                unit: '%',
                color: context.semanticColors.success,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // 外部传入的不同维度的图表
        ...children,
        const SizedBox(height: 20),

        // 各番茄钟专注明细
        const PomodoroPresetStatsSection(),
        const SizedBox(height: 20),

        // 历史明细记录
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  '专注历史明细',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              const Divider(height: 1),
              if (records.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      '暂无历史专注记录',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: records.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    // 按倒序排列，展示最新记录
                    final record = records[records.length - 1 - index];
                    return PomodoroRecordTile(
                      record: record,
                      onDeleteTap: () => _confirmDelete(context, record),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  // 确认删除历史记录
  Future<void> _confirmDelete(
    BuildContext context,
    PomodoroRecord record,
  ) async {
    final confirmed = await DialogUtils.showConfirmDialog(
      context: context,
      title: '删除专注记录',
      content: '确定要永久删除这条专注历史记录吗？',
      confirmText: '删除',
      isDestructive: true,
    );
    if (confirmed == true && mounted) {
      final provider = context.read<PomodoroProvider>();
      await provider.deleteRecord(record.id);
      setState(() {}); // 刷新页面
    }
  }
}
