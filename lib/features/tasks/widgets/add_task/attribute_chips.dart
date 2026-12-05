import 'package:flutter/material.dart';

class AttributeChips extends StatelessWidget {
  const AttributeChips({super.key, required this.tags, required this.onDelete});

  final List<String> tags;
  final Function(String) onDelete;

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: 3,
      runSpacing: 2,
      children: tags
          .map(
            (tag) => InputChip(
              label: Text(tag, style: const TextStyle(fontSize: 11)),
              onDeleted: () => onDelete(tag),
            ),
          )
          .toList(),
    );
  }
}
