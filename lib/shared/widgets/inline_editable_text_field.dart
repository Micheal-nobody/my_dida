import 'dart:async';

import 'package:flutter/material.dart';

class InlineEditableTextField extends StatefulWidget {
  const InlineEditableTextField({
    required this.value,
    required this.onSubmit,
    super.key,
    this.onFieldSubmitted,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.style,
    this.decoration = const InputDecoration(border: InputBorder.none),
    this.minLines,
    this.maxLines = 1,
    this.textInputAction,
  });

  final String value;
  final Future<void> Function(String value) onSubmit;
  final void Function(String value)? onFieldSubmitted;
  final EdgeInsetsGeometry padding;
  final TextStyle? style;
  final InputDecoration decoration;
  final int? minLines;
  final int? maxLines;
  final TextInputAction? textInputAction;

  @override
  State<InlineEditableTextField> createState() =>
      _InlineEditableTextFieldState();
}

class _InlineEditableTextFieldState extends State<InlineEditableTextField> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
    _focusNode.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    if (!mounted) return;
    if (_focusNode.hasFocus) {
      if (!_isEditing) {
        setState(() {
          _isEditing = true;
        });
      }
      return;
    }
    // 失焦即保存：点击空白处、切换输入框或关闭面板都会走到这里
    if (_isEditing) {
      unawaited(_commit(_controller.text));
    }
  }

  @override
  void didUpdateWidget(covariant InlineEditableTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing && _controller.text != widget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _commit(String rawValue) async {
    final value = rawValue.trim();
    if (value.isNotEmpty && value != widget.value) {
      await widget.onSubmit(value);
    }
    widget.onFieldSubmitted?.call(value);
    if (mounted && !_focusNode.hasFocus) {
      setState(() {
        _isEditing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: widget.padding,
    child: TextField(
      controller: _controller,
      focusNode: _focusNode,
      decoration: widget.decoration,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      textInputAction: widget.textInputAction,
      style:
          widget.style ??
          const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      // 移动端默认不会因点击空白处而失焦，这里显式失焦以触发保存
      onTapOutside: (_) => _focusNode.unfocus(),
    ),
  );
}
