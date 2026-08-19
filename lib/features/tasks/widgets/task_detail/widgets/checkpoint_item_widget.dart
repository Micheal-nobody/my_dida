import 'dart:async';

import 'package:flutter/material.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/models/task.dart';

class CheckpointItemWidget extends StatefulWidget {
  const CheckpointItemWidget({
    required this.task,
    required this.index,
    required this.checkpoint,
    this.onToggle,
    this.onRename,
    this.onDelete,
    this.onSubmitted,
    super.key,
  });

  final Task task;
  final int index;
  final CheckPoint checkpoint;
  final ValueChanged<bool>? onToggle;
  final Future<void> Function(String)? onRename;
  final VoidCallback? onDelete;
  final Future<void> Function(String)? onSubmitted;

  @override
  State<CheckpointItemWidget> createState() => _CheckpointItemWidgetState();
}

class _CheckpointItemWidgetState extends State<CheckpointItemWidget> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  Timer? _renameDebounce;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.checkpoint.name);
    if (widget.checkpoint.name.isEmpty) {
      _isEditing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _focusNode.requestFocus();
        }
      });
    }
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus && _isEditing) {
        _flushRename();
      }
    });
  }

  @override
  void didUpdateWidget(covariant CheckpointItemWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing && _controller.text != widget.checkpoint.name) {
      _controller.text = widget.checkpoint.name;
    }
  }

  @override
  void dispose() {
    _renameDebounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scheduleRename() {
    _renameDebounce?.cancel();
    _renameDebounce = Timer(const Duration(milliseconds: 400), _flushRename);
  }

  Future<void> _flushRename() async {
    _renameDebounce?.cancel();
    final trimmedValue = _controller.text.trim();
    if (trimmedValue.isEmpty || trimmedValue == widget.checkpoint.name) {
      if (mounted) {
        setState(() {
          _isEditing = false;
        });
      }
      return;
    }

    if (widget.onRename != null) {
      await widget.onRename!(trimmedValue);
    }
    if (mounted) {
      setState(() {
        _isEditing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final checkpoint = widget.checkpoint;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        leading: Checkbox(
          value: checkpoint.isDone,
          onChanged: (v) {
            if (v == null) return;
            widget.onToggle?.call(v);
          },
        ),
        title: _isEditing
            ? TextField(
                controller: _controller,
                focusNode: _focusNode,
                autofocus: true,
                style: TextStyle(
                  color: checkpoint.isDone
                      ? colorScheme.onSurfaceVariant
                      : colorScheme.onSurface,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  hintText: '步骤内容',
                ),
                onSubmitted: (value) async {
                  _renameDebounce?.cancel();
                  final trimmedValue = value.trim();
                  if (trimmedValue.isNotEmpty && widget.onSubmitted != null) {
                    await widget.onSubmitted!(trimmedValue);
                  }
                  if (mounted) {
                    setState(() {
                      _isEditing = false;
                    });
                  }
                },
                onChanged: (_) {
                  _scheduleRename();
                },
                onEditingComplete: () {},
              )
            : GestureDetector(
                onTap: () {
                  setState(() {
                    _isEditing = true;
                  });
                  _focusNode.requestFocus();
                },
                child: Text(
                  checkpoint.name.isEmpty ? '步骤内容' : checkpoint.name,
                  style: TextStyle(
                    color: checkpoint.isDone
                        ? colorScheme.onSurfaceVariant
                        : (checkpoint.name.isEmpty
                              ? colorScheme.onSurfaceVariant
                              : colorScheme.onSurface),
                  ),
                ),
              ),
        trailing: IconButton(
          icon: Icon(Icons.delete_outline, color: colorScheme.error),
          onPressed: () {
            widget.onDelete?.call();
          },
        ),
      ),
    );
  }
}
