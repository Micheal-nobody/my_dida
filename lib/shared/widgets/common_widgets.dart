import 'package:flutter/material.dart';
import 'package:my_dida/core/utils/time_formatter.dart';

/// 验证名称字段（习惯名称、任务名称等）
String? _name(String? value, {String? fieldName}) {
  if (value == null || value.trim().isEmpty) {
    return '请输入${fieldName ?? '内容'}';
  }

  if (value.trim().length < 2) {
    return '${fieldName ?? '名称'}至少需要2个字符';
  }

  if (value.trim().length > 50) {
    return '${fieldName ?? '名称'}不能超过50个字符';
  }

  return null;
}

/// 通用UI组件工具类，提取重复的UI组件
class CommonWidgets {
  /// 创建标准的文本输入框
  static Widget buildTextFormField({
    required TextEditingController controller,
    required String labelText,
    String? hintText,
    String? Function(String?)? validator = _name,
    TextInputType? keyboardType,
    int? maxLines = 1,
    bool enabled = true,
    Widget? suffixIcon,
    void Function(String)? onChanged,
  }) => TextFormField(
    controller: controller,
    decoration: InputDecoration(
      labelText: labelText,
      hintText: hintText ?? '请输入$labelText',
      border: const OutlineInputBorder(),
      suffixIcon: suffixIcon,
    ),
    validator: validator,
    keyboardType: keyboardType,
    maxLines: maxLines,
    enabled: enabled,
    onChanged: onChanged,
  );

  /// 创建图标选择器
  static Widget buildIconSelector({
    required List<Map<String, dynamic>> icons,
    required String selectedIcon,
    required void Function(String) onIconSelected,
    double iconSize = 50,
    Color? selectedColor,
    Color? unselectedColor,
  }) => Builder(
    builder: (context) {
      final colorScheme = Theme.of(context).colorScheme;
      final activeSelectedColor = selectedColor ?? colorScheme.primary;
      final activeUnselectedColor =
          unselectedColor ?? colorScheme.surfaceContainerHighest;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: icons.map((iconData) {
          final isSelected = selectedIcon == iconData['name'];
          return GestureDetector(
            onTap: () => onIconSelected(iconData['name']),
            child: Container(
              width: iconSize,
              height: iconSize,
              decoration: BoxDecoration(
                color: isSelected ? activeSelectedColor : activeUnselectedColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSelected ? activeSelectedColor : colorScheme.outline,
                  width: 2,
                ),
              ),
              child: Icon(
                iconData['icon'],
                color: isSelected
                    ? colorScheme.onPrimary
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }).toList(),
      );
    },
  );

  /// 创建时间选择按钮
  static Widget buildTimeSelector({
    required TimeOfDay? selectedTime,
    required void Function() onTap,
    String? label,
    VoidCallback? onClear,
  }) => Row(
    children: [
      if (label != null) Text('$label: '),
      TextButton(
        onPressed: onTap,
        child: Text(
          selectedTime != null
              ? TimeFormatter.formatTimeOfDay(selectedTime)
              : '未设置',
          style: const TextStyle(fontSize: 16),
        ),
      ),
      if (onClear != null && selectedTime != null)
        IconButton(
          icon: const Icon(Icons.clear, size: 18),
          onPressed: onClear,
          tooltip: '清除提醒时间',
        ),
    ],
  );

  /// 创建标准的间距
  static Widget buildSpacing({double height = 16, double width = 16}) =>
      SizedBox(height: height, width: width);
}
