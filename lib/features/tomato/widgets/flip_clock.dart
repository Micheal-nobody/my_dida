import 'dart:math' as math;

import 'package:flutter/material.dart';

class FlipClock extends StatelessWidget {
  final int totalSeconds;
  final TextStyle style;
  final Color backgroundColor;
  final Color foregroundColor;

  const FlipClock({
    super.key,
    required this.totalSeconds,
    required this.style,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final safeTotalSeconds = math.max(0, totalSeconds);
    final minutes = safeTotalSeconds ~/ 60;
    final seconds = safeTotalSeconds % 60;
    final semanticsLabel =
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';

    final m1 = minutes ~/ 10;
    final m2 = minutes % 10;
    final s1 = seconds ~/ 10;
    final s2 = seconds % 10;

    return Semantics(
      label: semanticsLabel,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FlipDigit(
              value: m1,
              style: style,
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
            ),
            const SizedBox(width: 4),
            FlipDigit(
              value: m2,
              style: style,
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
            ),
            _buildColon(context),
            FlipDigit(
              value: s1,
              style: style,
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
            ),
            const SizedBox(width: 4),
            FlipDigit(
              value: s2,
              style: style,
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColon(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6.0),
      child: Text(':', style: style.copyWith(color: foregroundColor)),
    );
  }
}

class FlipDigit extends StatefulWidget {
  final int value;
  final TextStyle style;
  final Color backgroundColor;
  final Color foregroundColor;

  const FlipDigit({
    super.key,
    required this.value,
    required this.style,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  State<FlipDigit> createState() => _FlipDigitState();
}

class _FlipDigitState extends State<FlipDigit>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  late int _oldValue;
  late int _newValue;

  @override
  void initState() {
    super.initState();
    _oldValue = widget.value;
    _newValue = widget.value;
    _controller = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );
    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void didUpdateWidget(covariant FlipDigit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _newValue) {
      _oldValue = _newValue;
      _newValue = widget.value;
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _oldValue = _newValue;
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildSingleCard(
    int val,
    TextStyle style,
    Color bg,
    Color fg,
    double width,
    double height,
  ) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: fg.withValues(alpha: 0.12)),
      ),
      alignment: Alignment.center,
      child: Text(
        '$val',
        style: style.copyWith(
          color: fg,
          height: 1.0,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  Widget _buildTopHalf(int val, double width, double height) {
    return ClipRect(
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 0.5,
        child: _buildSingleCard(
          val,
          widget.style,
          widget.backgroundColor,
          widget.foregroundColor,
          width,
          height,
        ),
      ),
    );
  }

  Widget _buildBottomHalf(int val, double width, double height) {
    return ClipRect(
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 0.5,
        child: _buildSingleCard(
          val,
          widget.style,
          widget.backgroundColor,
          widget.foregroundColor,
          width,
          height,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double fontSize = widget.style.fontSize ?? 64.0;
    final double digitWidth = fontSize * 0.75;
    final double digitHeight = fontSize * 1.2;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          final double t = _animation.value;

          if (_oldValue == _newValue || t == 1.0) {
            return _buildDigitFrame(
              digitWidth,
              digitHeight,
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTopHalf(_newValue, digitWidth, digitHeight),
                  const SizedBox(height: 1),
                  _buildBottomHalf(_newValue, digitWidth, digitHeight),
                ],
              ),
            );
          }

          final Widget backgroundTop = _buildTopHalf(
            _newValue,
            digitWidth,
            digitHeight,
          );
          final Widget backgroundBottom = _buildBottomHalf(
            _oldValue,
            digitWidth,
            digitHeight,
          );

          return _buildDigitFrame(
            digitWidth,
            digitHeight,
            Stack(
              children: [
                // 下层背景
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    backgroundTop,
                    const SizedBox(height: 1),
                    backgroundBottom,
                  ],
                ),
                // 上层动画
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (t < 0.5)
                      Transform(
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.003)
                          ..rotateX(-t * math.pi),
                        alignment: Alignment.bottomCenter,
                        child: _buildTopHalf(
                          _oldValue,
                          digitWidth,
                          digitHeight,
                        ),
                      )
                    else
                      backgroundTop,
                    const SizedBox(height: 1),
                    if (t >= 0.5)
                      Transform(
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.003)
                          ..rotateX((1.0 - t) * math.pi),
                        alignment: Alignment.topCenter,
                        child: _buildBottomHalf(
                          _newValue,
                          digitWidth,
                          digitHeight,
                        ),
                      )
                    else
                      backgroundBottom,
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: t < 0.5 ? 0 : digitHeight / 2 + 1,
                  height: digitHeight / 2,
                  child: IgnorePointer(
                    child: ColoredBox(
                      color: Colors.black.withValues(
                        alpha: t < 0.5 ? t * 0.28 : (1 - t) * 0.28,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: digitHeight / 2,
                  child: Container(
                    height: 1,
                    color: widget.foregroundColor.withValues(alpha: 0.2),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDigitFrame(double width, double height, Widget child) {
    return Container(
      width: width,
      height: height + 1,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}
