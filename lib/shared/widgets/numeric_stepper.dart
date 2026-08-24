import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class NumericStepper extends StatefulWidget {
  const NumericStepper({
    required this.controller,
    required this.label,
    super.key,
    this.min = 1,
    this.max = 999999,
    this.step = 1,
    this.errorText,
    this.onChanged,
  }) : assert(min <= max),
       assert(step > 0);

  final TextEditingController controller;
  final String label;
  final int min;
  final int max;
  final int step;
  final String? errorText;
  final ValueChanged<String>? onChanged;

  @override
  State<NumericStepper> createState() => _NumericStepperState();
}

class _NumericStepperState extends State<NumericStepper> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChanged);
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    super.dispose();
  }

  void _handleFocusChanged() {
    if (!_focusNode.hasFocus) _normalizeValue();
  }

  int _clamp(int value) {
    if (value < widget.min) return widget.min;
    if (value > widget.max) return widget.max;
    return value;
  }

  void _setValue(int value) {
    final text = _clamp(value).toString();
    if (widget.controller.text == text) return;
    widget.controller.text = text;
    widget.onChanged?.call(text);
  }

  void _normalizeValue() {
    final value = int.tryParse(widget.controller.text);
    _setValue(value ?? widget.min);
  }

  void _changeBy(int delta) {
    final value = int.tryParse(widget.controller.text);
    _setValue(value == null ? widget.min : value + delta);
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        icon: const Icon(Icons.remove_circle_outline),
        onPressed: () => _changeBy(-widget.step),
      ),
      SizedBox(
        width: 100,
        child: TextField(
          controller: widget.controller,
          focusNode: _focusNode,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            suffixText: widget.label,
            hintText: '输入数值',
            errorText: widget.errorText,
          ),
          onChanged: widget.onChanged,
        ),
      ),
      IconButton(
        icon: const Icon(Icons.add_circle_outline),
        onPressed: () => _changeBy(widget.step),
      ),
    ],
  );
}
