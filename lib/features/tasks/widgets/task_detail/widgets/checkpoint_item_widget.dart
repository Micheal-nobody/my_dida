import 'dart:async';

import 'package:flutter/material.dart';
import 'package:my_dida/features/tasks/models/check_point.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card/task_checkbox.dart';

class CheckpointItemWidget extends StatefulWidget {
  const CheckpointItemWidget({
    required this.checkpoint,
    required this.onChanged,
    required this.onDelete,
    required this.onSubmitted,
    super.key,
  });

  final CheckPoint checkpoint;
  final Future<void> Function(CheckPoint) onChanged;
  final Future<void> Function() onDelete;
  final Future<void> Function(CheckPoint) onSubmitted;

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

    await widget.onChanged(widget.checkpoint.copyWith(name: trimmedValue));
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
        leading: TaskCheckbox(
          value: checkpoint.isDone,
          onChanged: (v) {
            widget.onChanged(checkpoint.copyWith(isDone: v));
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
                ),
                onSubmitted: (value) async {
                  _renameDebounce?.cancel();
                  final trimmedValue = value.trim();
                  if (trimmedValue.isNotEmpty) {
                    await widget.onSubmitted(
                      widget.checkpoint.copyWith(name: trimmedValue),
                    );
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
                  checkpoint.name,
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
            widget.onDelete();
          },
        ),
      ),
    );
  }
}
