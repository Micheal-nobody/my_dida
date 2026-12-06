import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/features/data_transfer/services/data_refresh_coordinator.dart';
import 'package:my_dida/features/data_transfer/services/data_transfer_service.dart';
import 'package:my_dida/features/pomodoro/providers/pomodoro_provider.dart';
import 'package:my_dida/features/tasks/providers/task_page_provider.dart';
import 'package:provider/provider.dart';

void showExportDialog(BuildContext context) async {
  final transferService = getIt<DataTransferService>();
  final defaultPath = await transferService.getDefaultExportPath();
  final controller = TextEditingController(text: defaultPath);

  if (!context.mounted) return;

  final scaffoldMessenger = ScaffoldMessenger.of(context);

  await showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('导出数据'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('即将导出所有核心数据（任务、清单、习惯、打卡记录、番茄记录等）为本地备份文件。'),
          const SizedBox(height: Dimensions.paddingM),
          const Text(
            '导出路径：',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: Dimensions.paddingXS),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: '请输入导出文件绝对路径',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: Dimensions.paddingS,
                      vertical: Dimensions.paddingXS,
                    ),
                  ),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              const SizedBox(width: Dimensions.paddingS),
              IconButton(
                icon: const Icon(Icons.folder_open),
                onPressed: () async {
                  try {
                    final bytes = await transferService.createExportBytes();
                    final String? result = await FilePicker.saveFile(
                      dialogTitle: '选择备份文件保存位置',
                      fileName: 'dida_backup.json',
                      type: FileType.custom,
                      allowedExtensions: ['json'],
                      bytes: bytes,
                    );
                    if (result != null) {
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      }
                      scaffoldMessenger.showSnackBar(
                        SnackBar(content: Text('数据已成功导出至：$result')),
                      );
                    }
                  } on Object catch (_) {
                    final String? directoryPath =
                        await FilePicker.getDirectoryPath();
                    if (directoryPath != null) {
                      controller.text =
                          '$directoryPath${Platform.pathSeparator}dida_backup.json';
                    }
                  }
                },
                tooltip: '选择保存位置',
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () async {
            final path = controller.text.trim();
            if (path.isEmpty) {
              scaffoldMessenger.showSnackBar(
                const SnackBar(content: Text('路径不能为空')),
              );
              return;
            }
            Navigator.pop(dialogContext);
            try {
              await transferService.exportData(path);
              scaffoldMessenger.showSnackBar(
                SnackBar(content: Text('数据已成功导出至：$path')),
              );
            } on Object catch (e) {
              scaffoldMessenger.showSnackBar(
                SnackBar(content: Text('数据导出失败：$e')),
              );
            }
          },
          child: const Text('确认导出'),
        ),
      ],
    ),
  );
}

void showImportDialog(
  BuildContext context,
  ChecklistProvider checklistProvider,
) async {
  final transferService = getIt<DataTransferService>();
  final defaultPath = await transferService.getDefaultExportPath();
  final controller = TextEditingController(text: defaultPath);

  if (!context.mounted) return;

  final scaffoldMessenger = ScaffoldMessenger.of(context);
  DataTransferFormat selectedFormat = DataTransferFormat.myDida;

  await showDialog(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final colorScheme = Theme.of(context).colorScheme;
        return AlertDialog(
          title: const Text('导入数据'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '警告：导入备份数据将会清空当前应用中所有的核心业务数据！此操作无法撤销。',
                style: TextStyle(color: colorScheme.error),
              ),
              const SizedBox(height: Dimensions.paddingM),
              DropdownButtonFormField<DataTransferFormat>(
                initialValue: selectedFormat,
                decoration: const InputDecoration(
                  labelText: '导入格式',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: Dimensions.paddingS,
                    vertical: Dimensions.paddingXS,
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: DataTransferFormat.myDida,
                    child: Text('My Dida 备份 (JSON)'),
                  ),
                  DropdownMenuItem(
                    value: DataTransferFormat.didaCsv,
                    child: Text('滴答清单备份 (CSV)'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      selectedFormat = val;
                      controller.clear();
                    });
                  }
                },
              ),
              const SizedBox(height: Dimensions.paddingM),
              const Text(
                '备份文件路径：',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: Dimensions.paddingXS),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: '请输入备份文件绝对路径',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: Dimensions.paddingS,
                          vertical: Dimensions.paddingXS,
                        ),
                      ),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: Dimensions.paddingS),
                  IconButton(
                    icon: const Icon(Icons.folder_open),
                    onPressed: () async {
                      final result = await FilePicker.pickFiles(
                        type: FileType.custom,
                        allowedExtensions:
                            selectedFormat == DataTransferFormat.myDida
                            ? ['json']
                            : ['csv'],
                      );
                      if (result != null && result.files.single.path != null) {
                        controller.text = result.files.single.path!;
                      }
                    },
                    tooltip: '选择备份文件',
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colorScheme.error,
                foregroundColor: colorScheme.onError,
              ),
              onPressed: () async {
                final path = controller.text.trim();
                if (path.isEmpty) {
                  scaffoldMessenger.showSnackBar(
                    const SnackBar(content: Text('路径不能为空')),
                  );
                  return;
                }

                final refreshCoordinator = _dataRefreshCoordinator(
                  context,
                  checklistProvider,
                );

                Navigator.pop(dialogContext);
                try {
                  await transferService.importData(
                    path,
                    format: selectedFormat,
                  );
                  await refreshCoordinator.refreshAfterDatabaseReplacement();

                  scaffoldMessenger.showSnackBar(
                    const SnackBar(content: Text('数据导入成功，界面已更新')),
                  );
                } on Object catch (e) {
                  scaffoldMessenger.showSnackBar(
                    SnackBar(content: Text('数据导入失败：$e')),
                  );
                }
              },
              child: const Text('确认导入并覆写'),
            ),
          ],
        );
      },
    ),
  );
}

void showDeleteDialog(
  BuildContext context,
  ChecklistProvider checklistProvider,
) async {
  final transferService = getIt<DataTransferService>();
  final scaffoldMessenger = ScaffoldMessenger.of(context);

  await showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('删除所有数据'),
      content: Text(
        '警告：该操作将永久删除您的所有任务、清单、习惯、打卡记录、番茄记录！此操作是不可逆的，确认要继续吗？',
        style: TextStyle(color: Theme.of(dialogContext).colorScheme.error),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('取消'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(dialogContext).colorScheme.error,
            foregroundColor: Theme.of(dialogContext).colorScheme.onError,
          ),
          onPressed: () async {
            final refreshCoordinator = _dataRefreshCoordinator(
              context,
              checklistProvider,
            );

            Navigator.pop(dialogContext);
            try {
              await transferService.clearData();
              await refreshCoordinator.refreshAfterDatabaseReplacement();

              scaffoldMessenger.showSnackBar(
                const SnackBar(content: Text('所有业务实体数据已成功清除')),
              );
            } on Object catch (e) {
              scaffoldMessenger.showSnackBar(
                SnackBar(content: Text('删除数据失败：$e')),
              );
            }
          },
          child: const Text('确认删除'),
        ),
      ],
    ),
  );
}

DataRefreshCoordinator _dataRefreshCoordinator(
  BuildContext context,
  ChecklistProvider checklistProvider,
) => DataRefreshCoordinator(
  checklistProvider: checklistProvider,
  taskPageProvider: context.read<TaskPageProvider>(),
  pomodoroProvider: context.read<PomodoroProvider>(),
);
