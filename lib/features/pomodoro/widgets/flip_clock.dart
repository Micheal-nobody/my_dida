import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A countdown clock rendered as independently animated flip digits.
///
/// Minutes use a minimum of two digits and expand when the duration exceeds
/// 99 minutes. Negative durations are clamped to zero.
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

  List<Widget> _buildDigits(String value, String keyPrefix) {
    final digits = value.split('');
    final children = <Widget>[];

    for (var index = 0; index < digits.length; index++) {
      // Key digits by their position from the right. When the minute count
      // gains a digit, existing lower-order digits keep their State objects.
      final positionFromRight = digits.length - index - 1;

      if (index > 0) {
        children.add(const SizedBox(width: 4));
      }

      children.add(
        FlipDigit(
          key: ValueKey('$keyPrefix-$positionFromRight'),
          value: int.parse(digits[index]),
          style: style,
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
        ),
      );
    }

    return children;
  }

  @override
  Widget build(BuildContext context) {
    final safeTotalSeconds = math.max(0, totalSeconds);
    final minutes = safeTotalSeconds ~/ 60;
    final seconds = safeTotalSeconds % 60;

    final minuteText = minutes.toString().padLeft(2, '0');
    final secondText = seconds.toString().padLeft(2, '0');
    final semanticsLabel = '$minuteText:$secondText';

    return Semantics(
      label: semanticsLabel,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ..._buildDigits(minuteText, 'minute'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(':', style: style.copyWith(color: foregroundColor)),
            ),
            ..._buildDigits(secondText, 'second'),
          ],
        ),
      ),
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
  static const _animationDuration = Duration(milliseconds: 350);

  late final AnimationController _controller;
  late final Animation<double> _animation;

  late int _oldValue;
  late int _newValue;
  late bool _animationsDisabled;

  @override
  void initState() {
    super.initState();

    _oldValue = widget.value;
    _newValue = widget.value;
    // MediaQuery is read in didChangeDependencies, not in initState.
    _animationsDisabled = false;

    _controller = AnimationController(
      duration: _animationDuration,
      vsync: this,
      value: 1,
    );
    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final animationsDisabled =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    if (animationsDisabled && !_animationsDisabled) {
      _snapToValue(widget.value);
    }

    _animationsDisabled = animationsDisabled;
  }

  @override
  void didUpdateWidget(covariant FlipDigit oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.value == _newValue) {
      return;
    }

    if (_animationsDisabled) {
      _snapToValue(widget.value);
      return;
    }

    // Latest-value-wins:
    // If a new value arrives during an animation, discard the in-flight
    // transition and animate from the previous target to the newest target.
    // This is appropriate for clocks: stale intermediate values are not queued.
    _oldValue = _newValue;
    _newValue = widget.value;
    _controller.forward(from: 0);
  }

  void _snapToValue(int value) {
    _oldValue = value;
    _newValue = value;
    _controller.value = 1;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  TextStyle get _digitTextStyle => widget.style.copyWith(
    color: widget.foregroundColor,
    height: 1,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// A complete card with its background, border, rounded corners and digit.
  Widget _buildCard(int value, double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: widget.foregroundColor.withValues(alpha: 0.12),
        ),
      ),
      alignment: Alignment.center,
      child: Text('$value', style: _digitTextStyle),
    );
  }

  /// Shows the upper half of a full-height card.
  ///
  /// OverflowBox is intentional: the card must keep [height] as its layout
  /// height even though this viewport is only half as tall. ClipRect then
  /// reveals the upper half without shrinking/re-layouting the card.
  Widget _buildTopHalf(int value, double width, double height) {
    return SizedBox(
      width: width,
      height: height / 2,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minWidth: width,
          maxWidth: width,
          minHeight: height,
          maxHeight: height,
          child: _buildCard(value, width, height),
        ),
      ),
    );
  }

  /// Shows the lower half of the same full-height card.
  ///
  /// Aligning the full-height child to the bottom moves its upper half above
  /// this viewport, exposing only the lower half while preserving the hinge.
  Widget _buildBottomHalf(int value, double width, double height) {
    return SizedBox(
      width: width,
      height: height / 2,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.bottomCenter,
          minWidth: width,
          maxWidth: width,
          minHeight: height,
          maxHeight: height,
          child: _buildCard(value, width, height),
        ),
      ),
    );
  }

  double _fadeOut(double t, double start, double end) {
    if (t <= start) return 1;
    if (t >= end) return 0;
    return 1 - (t - start) / (end - start);
  }

  double _fadeIn(double t, double start, double end) {
    if (t <= start) return 0;
    if (t >= end) return 1;
    return (t - start) / (end - start);
  }

  Widget _buildDivider(double halfHeight) {
    return Positioned(
      left: 0,
      right: 0,
      top: halfHeight - 0.5,
      child: IgnorePointer(
        child: ColoredBox(
          color: widget.foregroundColor.withValues(alpha: 0.22),
          child: const SizedBox(height: 1),
        ),
      ),
    );
  }

  Widget _buildStatic(double width, double height, double halfHeight) {
    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: widget.backgroundColor)),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildTopHalf(_newValue, width, height),
            _buildBottomHalf(_newValue, width, height),
          ],
        ),
        _buildDivider(halfHeight),
      ],
    );
  }

  Widget _buildFlipping(
    double t,
    double width,
    double height,
    double halfHeight,
  ) {
    final topFlapProgress = math.min(t * 2.0, 1.0).toDouble();
    final topFlapAngle = -topFlapProgress * math.pi / 2;
    final bottomProgress = ((t - 0.5) * 2.0).clamp(0.0, 1.0).toDouble();
    final bottomFlapAngle = (1.0 - bottomProgress) * math.pi / 2;

    // Both sides meet at t = 0.5. The transition interval is deliberately
    // short so the card background is exposed only around the hinge crossing.
    const fadeStart = 0.42;
    const hinge = 0.5;
    const fadeEnd = 0.54;

    final oldTopFlapOpacity = _fadeOut(t, fadeStart, hinge);
    final newTopStaticOpacity = _fadeIn(t, hinge, fadeEnd);
    final oldBottomStaticOpacity = _fadeOut(t, fadeStart, hinge);
    final newBottomFlapOpacity = _fadeIn(t, hinge, fadeEnd);

    final shadow = math.sin(t * math.pi);

    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: widget.backgroundColor)),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: halfHeight,
          child: ClipRect(
            child: Stack(
              children: [
                if (newTopStaticOpacity > 0)
                  Opacity(
                    opacity: newTopStaticOpacity,
                    child: _buildTopHalf(_newValue, width, height),
                  ),
                if (oldTopFlapOpacity > 0)
                  Opacity(
                    opacity: oldTopFlapOpacity,
                    child: Transform(
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.003)
                        ..rotateX(topFlapAngle),
                      alignment: Alignment.bottomCenter,
                      child: _buildTopHalf(_oldValue, width, height),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: halfHeight,
          height: halfHeight,
          child: ClipRect(
            child: Stack(
              children: [
                if (oldBottomStaticOpacity > 0)
                  Opacity(
                    opacity: oldBottomStaticOpacity,
                    child: _buildBottomHalf(_oldValue, width, height),
                  ),
                if (newBottomFlapOpacity > 0)
                  Opacity(
                    opacity: newBottomFlapOpacity,
                    child: Transform(
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.003)
                        ..rotateX(bottomFlapAngle),
                      alignment: Alignment.topCenter,
                      child: _buildBottomHalf(_newValue, width, height),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: halfHeight,
          child: IgnorePointer(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.10 * shadow),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: halfHeight,
          height: halfHeight,
          child: IgnorePointer(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.20 * shadow),
            ),
          ),
        ),
        _buildDivider(halfHeight),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final fontSize = widget.style.fontSize ?? 64.0;
    final digitTextStyle = _digitTextStyle;

    // Measure the actual width of a tabular digit instead of assuming that
    // every font uses exactly 0.75 * fontSize for its advance width.
    final textPainter = TextPainter(
      text: TextSpan(text: '0', style: digitTextStyle),
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();

    final digitWidth = textPainter.width + 12;
    textPainter.dispose();

    final digitHeight = fontSize * 1.2;
    final halfHeight = digitHeight / 2;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          final t = _animation.value;
          final isStatic = _oldValue == _newValue || t >= 1;

          return Container(
            width: digitWidth,
            height: digitHeight,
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
            child: isStatic
                ? _buildStatic(digitWidth, digitHeight, halfHeight)
                : _buildFlipping(t, digitWidth, digitHeight, halfHeight),
          );
        },
      ),
    );
  }
}
