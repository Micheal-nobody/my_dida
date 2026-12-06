import 'package:flutter/material.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';

class DataManagementSettingsSection extends StatelessWidget {
  const DataManagementSettingsSection({
    required this.borderColor,
    required this.onImport,
    required this.onExport,
    required this.onDelete,
    super.key,
  });

  final Color borderColor;
  final VoidCallback onImport;
  final VoidCallback onExport;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: Dimensions.paddingM,
        vertical: Dimensions.paddingXS,
      ),
      color: colorScheme.surfaceContainerLowest,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Dimensions.radiusL),
        side: BorderSide(color: borderColor),
      ),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('导入数据'),
            trailing: const Icon(Icons.chevron_right),
            onTap: onImport,
          ),
          Divider(height: 1, indent: 50, color: borderColor),
          ListTile(
            leading: const Icon(Icons.file_upload_outlined),
            title: const Text('导出数据'),
            trailing: const Icon(Icons.chevron_right),
            onTap: onExport,
          ),
          Divider(height: 1, indent: 50, color: borderColor),
          ListTile(
            leading: Icon(Icons.delete_outline, color: colorScheme.error),
            title: Text(
              '删除数据',
              style: TextStyle(color: colorScheme.error),
            ),
            trailing: Icon(Icons.chevron_right, color: colorScheme.error),
            onTap: onDelete,
          ),
        ],
      ),
    );
  }
}
