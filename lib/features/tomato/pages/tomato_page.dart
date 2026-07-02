import 'package:flutter/material.dart';
import 'package:my_dida/core/themes/theme_provider.dart';
import 'package:my_dida/features/tomato/models/custom_tomato.dart';
import 'package:my_dida/features/tomato/pages/tomato_summary_page.dart';
import 'package:my_dida/features/tomato/providers/tomato_provider.dart';
import 'package:my_dida/features/tomato/widgets/add_tomato_dialog.dart';
import 'package:my_dida/features/tomato/widgets/tomato_mini_control_bar.dart';
import 'package:my_dida/features/tomato/widgets/tomato_preset_card.dart';
import 'package:my_dida/features/tomato/widgets/tomato_settings_dialog.dart';
import 'package:provider/provider.dart';

class TomatoPage extends StatelessWidget {
  const TomatoPage({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TomatoProvider>();
    final colorTheme = context.theme;

    return Scaffold(
      backgroundColor: colorTheme.primary.withValues(alpha: 0.08), // 暖色调单色背景
      appBar: AppBar(
        title: Text(
          '番茄专注',
          style: TextStyle(
            color: colorTheme.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: colorTheme.textPrimary),
        actions: [
          IconButton(
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: colorTheme.textPrimary,
              size: 26,
            ),
            tooltip: '新建番茄钟',
            onPressed: () => AddTomatoDialog.show(context, provider),
          ),
          IconButton(
            icon: Icon(
              Icons.bar_chart_rounded,
              color: colorTheme.textPrimary,
              size: 28,
            ),
            tooltip: '专注统计',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const TomatoSummaryPage(),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(
              Icons.settings_outlined,
              color: colorTheme.textPrimary,
              size: 24,
            ),
            tooltip: '番茄设置',
            onPressed: () => TomatoSettingsDialog.show(context, provider),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 顶部自定义番茄钟预设列表
            Expanded(
              child: provider.customTomatoes.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.hourglass_empty_rounded,
                            size: 64,
                            color: colorTheme.textDisabled,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '暂无自定义番茄钟',
                            style: TextStyle(
                              fontSize: 16,
                              color: colorTheme.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colorTheme.primary,
                              foregroundColor: colorTheme.textOnPrimary,
                            ),
                            onPressed: () =>
                                AddTomatoDialog.show(context, provider),
                            icon: const Icon(Icons.add),
                            label: const Text('立即创建'),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 12.0,
                      ),
                      itemCount: provider.customTomatoes.length,
                      itemBuilder: (context, index) {
                        final tomato = provider.customTomatoes[index];
                        return TomatoPresetCard(
                          tomato: tomato,
                          onLongPress: () =>
                              _confirmDelete(context, provider, tomato),
                        );
                      },
                    ),
            ),
            // 底部常驻迷你倒计时控制栏
            if (provider.status != TomatoStatus.idle || provider.isRunning)
              const TomatoMiniControlBar(),
          ],
        ),
      ),
    );
  }

  // 长按删除确认对话框
  Future<void> _confirmDelete(
    BuildContext context,
    TomatoProvider provider,
    CustomTomato tomato,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除番茄预设'),
        content: Text('确定要删除自定义番茄钟“${tomato.name}”吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.theme.deleteButton,
            ),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.deleteCustomTomato(tomato.id);
    }
  }
}
