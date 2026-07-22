import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/ui_constants.dart';
import 'package:my_dida/core/themes/theme_provider.dart';

class DialogUtils {
  /// 显示通用的确认/取消对话框
  static Future<bool?> showConfirmDialog({
    required BuildContext context,
    required String title,
    required String content,
    String confirmText = '确定',
    String cancelText = '取消',
    bool isDestructive = false,
  }) {
    final colorTheme = context.theme;

    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(cancelText),
          ),
          if (isDestructive)
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: colorTheme.error,
                foregroundColor: colorTheme.textOnPrimary,
              ),
              child: Text(confirmText),
            )
          else
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirmText),
            ),
        ],
      ),
    );
  }

  /// 显示删除任务确认对话框
  static Future<bool?> showDeleteTaskConfirmDialog(BuildContext context) {
    return showConfirmDialog(
      context: context,
      title: '永久删除任务',
      content: '确认要删除此任务吗？',
      confirmText: UIStrings.delete,
      cancelText: UIStrings.cancel,
      isDestructive: true,
    );
  }
}
