import 'package:flutter/material.dart';

class SearchHistorySection extends StatelessWidget {
  const SearchHistorySection({
    required this.history,
    required this.onHistoryItemTapped,
    required this.onHistoryItemRemoved,
    required this.onClearHistoryTapped,
    super.key,
  });

  final List<String> history;
  final Function(String item) onHistoryItemTapped;
  final Function(String item) onHistoryItemRemoved;
  final VoidCallback onClearHistoryTapped;

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return Center(
        child: Text(
          '输入关键字搜索任务',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 14,
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '历史搜索',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        ...history.map(
          (item) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.history,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            title: Text(
              item,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 15,
              ),
            ),
            trailing: IconButton(
              icon: Icon(
                Icons.close,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 18,
              ),
              onPressed: () => onHistoryItemRemoved(item),
            ),
            onTap: () => onHistoryItemTapped(item),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: onClearHistoryTapped,
            child: Text(
              '清除历史搜索记录',
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
