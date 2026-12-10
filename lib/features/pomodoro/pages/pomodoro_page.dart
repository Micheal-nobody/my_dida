import 'package:flutter/material.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro.dart';
import 'package:my_dida/features/pomodoro/pages/pomodoro_preset_detail_page.dart';
import 'package:my_dida/features/pomodoro/pages/pomodoro_summary_page.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/features/pomodoro/widgets/add_pomodoro_dialog.dart';
import 'package:my_dida/features/pomodoro/widgets/pomodoro_mini_control_bar.dart';
import 'package:my_dida/features/pomodoro/widgets/pomodoro_preset_card.dart';
import 'package:my_dida/features/pomodoro/widgets/pomodoro_settings_dialog.dart';
import 'package:my_dida/shared/widgets/dialog_utils.dart';
import 'package:provider/provider.dart';

class PomodoroPage extends StatelessWidget {
  const PomodoroPage({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PomodoroProvider>();

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(
          '番茄专注',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 20,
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
            onPressed: () => AddPomodoroDialog.show(context, provider),
          ),
          IconButton(
            icon: Icon(
              Icons.bar_chart_rounded,
              color: Theme.of(context).colorScheme.onSurface,
              size: 28,
            ),
            tooltip: '专注统计',
            onPressed: () {
              Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(
                  builder: (context) => const PomodoroSummaryPage(),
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
            onPressed: () => PomodoroSettingsDialog.show(context, provider),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 顶部自定义番茄钟预设列表
            Expanded(
              child: provider.customPomodoros.isEmpty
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
                                AddPomodoroDialog.show(context, provider),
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
                      itemCount: provider.customPomodoros.length,
                      itemBuilder: (context, index) {
                        final pomodoro = provider.customPomodoros[index];
                        return PomodoroPresetCard(
                          pomodoro: pomodoro,
                          onTap: () {
                            if (provider.status ==
                                    PomodoroStatus.shortBreak ||
                                provider.status == PomodoroStatus.longBreak) {
                              // 跳过当前休息，用该预设开启新一轮专注
                              provider
                                ..skipBreak()
                                ..setActivePomodoro(pomodoro)
                                ..selectFocus()
                                ..start();
                            } else {
                              PomodoroPresetDetailPage.open(
                                context,
                                pomodoro,
                              );
                            }
                          },
                          onLongPress: () =>
                              _showPresetMenu(context, provider, pomodoro),
                        );
                      },
                    ),
            ),
            // 底部常驻迷你倒计时控制栏
            if (provider.status != PomodoroStatus.idle ||
                provider.isRunning ||
                provider.awaitingNextPhase)
              const PomodoroMiniControlBar(),
          ],
        ),
      ),
    );
  }

  // 长按弹出预设操作菜单：编辑 / 删除
  Future<void> _showPresetMenu(
    BuildContext context,
    PomodoroProvider provider,
    Pomodoro pomodoro,
  ) async {
    final selected = await showModalBottomSheet<_PresetAction>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('编辑'),
              onTap: () => Navigator.of(context).pop(_PresetAction.edit),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                '删除',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              onTap: () => Navigator.of(context).pop(_PresetAction.delete),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (selected == null || !context.mounted) return;
    switch (selected) {
      case _PresetAction.edit:
        await AddPomodoroDialog.edit(context, provider, pomodoro);
      case _PresetAction.delete:
        await _confirmDelete(context, provider, pomodoro);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    PomodoroProvider provider,
    Pomodoro pomodoro,
  ) async {
    final confirmed = await DialogUtils.showConfirmDialog(
      context: context,
      title: '删除番茄预设',
      content: '确定要删除自定义番茄钟"${pomodoro.name}"吗？',
      confirmText: '删除',
      isDestructive: true,
    );
    if (confirmed == true) {
      await provider.deletePomodoro(pomodoro.id);
    }
  }
}

enum _PresetAction { edit, delete }
