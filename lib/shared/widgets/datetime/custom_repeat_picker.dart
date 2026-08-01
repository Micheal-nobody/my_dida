import 'package:flutter/material.dart';
import 'package:my_dida/shared/widgets/datetime/repeat_picker_utils.dart';

class CustomRepeatPicker extends StatefulWidget {
  const CustomRepeatPicker({
    required this.selectedRepeat,
    super.key,
    this.baseDate,
  });

  static Future<String?> show({
    required BuildContext context,
    required String selectedRepeat,
    DateTime? baseDate,
  }) => showDialog<String>(
    context: context,
    builder: (context) =>
        CustomRepeatPicker(selectedRepeat: selectedRepeat, baseDate: baseDate),
  );

  final String selectedRepeat;
  final DateTime? baseDate;

  @override
  State<CustomRepeatPicker> createState() => _CustomRepeatPickerState();
}

class _CustomRepeatPickerState extends State<CustomRepeatPicker> {
  late String _currentSelection;

  @override
  void initState() {
    super.initState();
    _currentSelection = widget.selectedRepeat;
  }

  @override
  Widget build(BuildContext context) {
    final repeatOptions = buildRepeatOptions(widget.baseDate);
    return Dialog(
      child: Container(
        width: 320,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '重复',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: repeatOptions.asMap().entries.map((entry) {
                    final index = entry.key;
                    final option = entry.value;
                    final isSelected = option == _currentSelection;

                    return Column(
                      children: [
                        ListTile(
                          dense: true,
                          visualDensity: const VisualDensity(
                            vertical: -3,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                          ),
                          title: Text(
                            option,
                            style: TextStyle(
                              fontSize: 14,
                              color: isSelected
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context).colorScheme.onSurface,
                              fontWeight: isSelected
                                  ? FontWeight.w500
                                  : FontWeight.normal,
                            ),
                          ),
                          trailing: isSelected
                              ? Icon(
                                  Icons.check,
                                  color: Theme.of(context).colorScheme.primary,
                                  size: 18,
                                )
                              : null,
                          onTap: () {
                            setState(() {
                              _currentSelection = option;
                            });
                          },
                        ),
                        if (index == 4 || index == 7)
                          Divider(
                            height: 1,
                            color: Theme.of(context).colorScheme.outline,
                          ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: Text(
                    '取消',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () {
                    Navigator.pop(context, _currentSelection);
                  },
                  child: Text(
                    '确定',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
