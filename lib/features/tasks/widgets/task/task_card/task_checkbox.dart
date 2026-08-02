import 'package:flutter/material.dart';

class TaskCheckbox extends StatelessWidget {
  const TaskCheckbox({
    super.key,
    required this.value,
    this.width = 20,
    this.height = 20,
    this.borderColor,
    this.onChanged,
  });

  final bool value;
  final double width;
  final double height;
  final void Function(bool)? onChanged;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged?.call(!value),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          border: Border.all(
            color: borderColor ?? Theme.of(context).colorScheme.primary,
            width: 2,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: value
            ? Icon(
                Icons.check_rounded,
                color: Theme.of(context).colorScheme.primary,
                size: 16,
              )
            : null,
      ),
    );
  }
}
