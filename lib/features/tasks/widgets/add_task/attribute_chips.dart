import 'package:flutter/material.dart';

class AttributeChips extends StatelessWidget {
  const AttributeChips({super.key, required this.tags, required this.onDelete,});

  final List<String> tags;
  final Function(String) onDelete;


  @override
  Widget build(BuildContext context) {

    if (tags.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: tags
            .map(
              (tag) => InputChip(
                label: Text(tag, style: const TextStyle(fontSize: 11)),
                onDeleted: () => onDelete(tag),
              ),
            )
            .toList(),
      ),
    );
  }
}
