import 'package:flutter/material.dart';

class TagPickerDialog extends StatefulWidget {
  const TagPickerDialog({
    required this.initialTags,
    required this.allTags,
    this.title = '选择标签',
    super.key,
  });

  final List<String> initialTags;
  final List<String> allTags;
  final String title;

  @override
  State<TagPickerDialog> createState() => _TagPickerDialogState();

  static Future<List<String>?> show(
    BuildContext context, {
    required List<String> initialTags,
    required List<String> allTags,
    String title = '选择标签',
  }) => showDialog<List<String>>(
    context: context,
    builder: (context) => TagPickerDialog(
      initialTags: initialTags,
      allTags: allTags,
      title: title,
    ),
  );
}

class _TagPickerDialogState extends State<TagPickerDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<String> _selectedTags = [];
  List<String> _allTags = [];
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _selectedTags = List.from(widget.initialTags);
    _allTags = List.from(widget.allTags);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleTag(String tag) {
    setState(() {
      if (_selectedTags.contains(tag)) {
        _selectedTags.remove(tag);
      } else {
        _selectedTags.add(tag);
      }
    });
  }

  void _createAndSelectTag(String newTag) {
    final trimmed = newTag.trim();
    if (trimmed.isEmpty) return;

    setState(() {
      if (!_allTags.contains(trimmed)) {
        _allTags.add(trimmed);
      }
      if (!_selectedTags.contains(trimmed)) {
        _selectedTags.add(trimmed);
      }
      _searchController.clear();
      _searchQuery = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    // Filter tags based on search query
    final filteredTags = _allTags
        .where((tag) => tag.toLowerCase().contains(_searchQuery.toLowerCase()))
        .toList();

    // Check if the exact search query exists in the list
    final exactMatchExists = _allTags.any(
      (tag) => tag.toLowerCase() == _searchQuery.trim().toLowerCase(),
    );
    final showCreateOption =
        _searchQuery.trim().isNotEmpty && !exactMatchExists;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.85,
        height: MediaQuery.of(context).size.height * 0.6,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.check,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    onPressed: () => Navigator.pop(context, _selectedTags),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Search Box
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: '搜索或创建标签',
                  prefixIcon: Icon(
                    Icons.search,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            size: 20,
                          ),
                          onPressed: () {
                            setState(() {
                              _searchController.clear();
                              _searchQuery = '';
                            });
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val;
                  });
                },
                onSubmitted: (val) {
                  if (val.trim().isNotEmpty && !exactMatchExists) {
                    _createAndSelectTag(val);
                  }
                },
              ),
            ),

            // Tags list
            Expanded(
              child: ListView(
                children: [
                  if (showCreateOption)
                    ListTile(
                      leading: Icon(
                        Icons.add,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      title: Text(
                        '创建新标签 "${_searchQuery.trim()}"',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      onTap: () => _createAndSelectTag(_searchQuery),
                    ),
                  ...filteredTags.map((tag) {
                    final isSelected = _selectedTags.contains(tag);
                    return ListTile(
                      leading: Icon(
                        Icons.label_outline,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      title: Text(tag),
                      trailing: Checkbox(
                        value: isSelected,
                        activeColor: Theme.of(context).colorScheme.primary,
                        onChanged: (val) {
                          _toggleTag(tag);
                        },
                      ),
                      onTap: () => _toggleTag(tag),
                    );
                  }),
                  if (filteredTags.isEmpty && !showCreateOption)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          '暂无标签',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
