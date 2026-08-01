import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:my_dida/core/validators/form_validators.dart';
import 'package:my_dida/features/checklist/models/checklist_vo.dart';
import 'package:my_dida/features/checklist/providers/checklist_provider.dart';
import 'package:my_dida/shared/widgets/base_form_dialog.dart';
import 'package:my_dida/shared/widgets/common_widgets.dart';
import 'package:provider/provider.dart';

class AddChecklistDialog extends BaseFormDialog {
  // null for create, not null for edit

  const AddChecklistDialog({super.key, this.checklist});

  final ChecklistVO? checklist;

  @override
  State<AddChecklistDialog> createState() => _AddChecklistDialogState();
}

/// 按色系分组的清单预设颜色。
const List<List<Color>> selectorColorGroups = [
  [Colors.red, Colors.pink, Colors.deepOrange, Colors.orange],
  [Colors.purple, Colors.deepPurple, Colors.indigo, Color(0xFF7E57C2)],
  [Colors.blue, Colors.lightBlue, Colors.cyan, Colors.teal],
  [Colors.green, Colors.lightGreen, Colors.lime, Colors.yellow],
  [Colors.amber, Colors.brown, Colors.grey, Colors.blueGrey],
];

const List<String> _selectorColorGroupLabels = ['红橙', '紫色', '蓝青', '绿黄', '中性'];

class _AddChecklistDialogState extends BaseFormDialogState<AddChecklistDialog> {
  final _nameController = TextEditingController();
  late final ChecklistVO? checklist;
  Color _selectedColor = Colors.blue;

  bool get _isPresetColor =>
      selectorColorGroups.expand((colors) => colors).contains(_selectedColor);

  @override
  String get dialogTitle => checklist == null ? '创建清单' : '编辑清单';

  @override
  void initState() {
    super.initState();
    checklist = widget.checklist;
    if (checklist != null) {
      _nameController.text = checklist!.name;
      _selectedColor = checklist!.color;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget buildFormContent(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CommonWidgets.buildTextFormField(
        controller: _nameController,
        labelText: '清单名',
        validator: FormValidators.name,
      ),
      CommonWidgets.buildSpacing(),
      const Align(
        alignment: Alignment.centerLeft,
        child: Text('选择颜色:', style: TextStyle(fontSize: 16)),
      ),
      CommonWidgets.buildSpacing(height: 10),
      for (var index = 0; index < selectorColorGroups.length; index++) ...[
        _buildColorGroup(
          _selectorColorGroupLabels[index],
          selectorColorGroups[index],
        ),
        if (index != selectorColorGroups.length - 1)
          CommonWidgets.buildSpacing(height: 8),
      ],
      CommonWidgets.buildSpacing(),
      OutlinedButton.icon(
        key: const Key('custom_color_button'),
        onPressed: _showCustomColorPicker,
        icon: _ColorSwatch(
          color: _selectedColor,
          selected: !_isPresetColor,
          size: 28,
          key: const Key('custom_color_preview'),
        ),
        label: const Text('自定义颜色'),
      ),
    ],
  );

  Widget _buildColorGroup(String label, List<Color> colors) => Row(
    key: Key('color_group_$label'),
    children: [
      SizedBox(width: 44, child: Text(label)),
      const SizedBox(width: 8),
      for (var index = 0; index < colors.length; index++) ...[
        Expanded(
          child: Center(
            child: _ColorSwatch(
              key: Key('preset_color_${colors[index].toARGB32()}'),
              color: colors[index],
              selected: _selectedColor == colors[index],
              onTap: () => setState(() => _selectedColor = colors[index]),
            ),
          ),
        ),
        if (index != colors.length - 1) const SizedBox(width: 4),
      ],
    ],
  );

  Future<void> _showCustomColorPicker() async {
    var draftColor = _selectedColor.withValues(alpha: 1);
    final pickedColor = await showDialog<Color>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('自定义颜色'),
        content: SingleChildScrollView(
          child: ColorPicker(
            pickerColor: draftColor,
            onColorChanged: (color) {
              draftColor = color.withValues(alpha: 1);
            },
            enableAlpha: false,
            portraitOnly: true,
            displayThumbColor: true,
            pickerAreaHeightPercent: 0.75,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const Key('confirm_custom_color'),
            onPressed: () => Navigator.of(dialogContext).pop(draftColor),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (pickedColor != null && mounted) {
      setState(() => _selectedColor = pickedColor);
    }
  }

  @override
  Future<void> onConfirm() async {
    final provider = Provider.of<ChecklistProvider>(context, listen: false);

    if (checklist == null) {
      await provider.createChecklist(
        _nameController.text.trim(),
        _selectedColor,
      );
    } else {
      final updatedBox = checklist!.copyWith(
        name: _nameController.text.trim(),
        color: _selectedColor,
      );
      await provider.updateChecklist(updatedBox);
    }
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    super.key,
    required this.color,
    required this.selected,
    this.onTap,
    this.size = 40,
  });

  final Color color;
  final bool selected;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final checkColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: '颜色 ${color.toARGB32().toRadixString(16).padLeft(8, '0')}',
      child: Material(
        color: Colors.transparent,
        child: InkResponse(
          onTap: onTap,
          radius: size / 2 + 4,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: selected
                ? Icon(
                    Icons.check,
                    key: const Key('selected_color_check'),
                    color: checkColor,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
