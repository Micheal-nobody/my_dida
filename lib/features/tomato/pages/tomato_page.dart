import 'package:flutter/material.dart';
import 'package:my_dida/features/tomato/models/custom_tomato.dart';
import 'package:my_dida/features/tomato/pages/tomato_summary_page.dart';
import 'package:my_dida/features/tomato/providers/tomato_provider.dart';
import 'package:my_dida/features/tomato/widgets/add_tomato_dialog.dart';
import 'package:my_dida/features/tomato/widgets/tomato_mini_control_bar.dart';
import 'package:my_dida/features/tomato/widgets/tomato_preset_card.dart';
import 'package:my_dida/features/tomato/widgets/tomato_settings_dialog.dart';
import 'package:my_dida/shared/widgets/dialog_utils.dart';
import 'package:provider/provider.dart';

class TomatoPage extends StatelessWidget {
  const TomatoPage({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TomatoProvider>();

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        title: Text(
          '番茄专注',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
        iconTheme: IconThemeData(
          color: Theme.of(context).colorScheme.onSurface,
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: Theme.of(context).colorScheme.onSurface,
              size: 26,
            ),
            tooltip: '新建番茄钟',
            onPressed: () => AddTomatoDialog.show(context, provider),
          ),
          IconButton(
            icon: Icon(
              Icons.bar_chart_rounded,
              color: Theme.of(context).colorScheme.onSurface,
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
              color: Theme.of(context).colorScheme.onSurface,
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
                            color: Theme.of(context).disabledColor,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '暂无自定义番茄钟',
                            style: TextStyle(
                              fontSize: 16,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.onPrimary,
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
    final confirmed = await DialogUtils.showConfirmDialog(
      context: context,
      title: '删除番茄预设',
      content: '确定要删除自定义番茄钟“${tomato.name}”吗？',
      confirmText: '删除',
      isDestructive: true,
    );
    if (confirmed == true) {
      await provider.deleteCustomTomato(tomato.id);
    }
  }
}
