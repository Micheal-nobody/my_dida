import 'package:flutter/material.dart';

class SelectionRow extends StatelessWidget {
  const SelectionRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    super.key,
    this.valueColor,
    this.isSelected = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final Color? valueColor;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selectedColor = valueColor ?? colorScheme.primary;

    return Material(
      color: isSelected
          ? selectedColor.withValues(alpha: 0.1)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          child: Row(
            children: [
              Icon(
                icon,
                color: isSelected
                    ? selectedColor
                    : colorScheme.onSurfaceVariant,
                size: 20,
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  color: isSelected ? selectedColor : colorScheme.onSurface,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              const Spacer(),
              Text(
                '$value >',
                style: TextStyle(
                  fontSize: 16,
                  color: isSelected
                      ? selectedColor
                      : (valueColor ?? colorScheme.onSurfaceVariant),
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
