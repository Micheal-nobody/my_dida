import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:my_dida/features/tomato/providers/tomato_provider.dart';
import 'package:provider/provider.dart';

class TimerClockDisplay extends StatelessWidget {
  final int styleIndex;
  final bool isImmersive;
  final Color foregroundColor;
  final Color subForegroundColor;

  const TimerClockDisplay({
    super.key,
    required this.styleIndex,
    required this.isImmersive,
    required this.foregroundColor,
    required this.subForegroundColor,
  });

  // 格式化时间为 分:秒
  String _formatTime(int totalSeconds) {
    final minutes = (totalSeconds / 60).floor().toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TomatoProvider>();
    final displaySeconds = provider.countUpMode
        ? (provider.totalDuration - provider.duration)
        : provider.duration;

    if (styleIndex == 0) {
      // Style 0: 圆环进度条模式
      return Stack(
        alignment: Alignment.center,
        children: [
          // 圆环背景
          SizedBox(
            width: isImmersive ? 280 : 250,
            height: isImmersive ? 280 : 250,
            child: CircularProgressIndicator(
              value: provider.totalDuration > 0
                  ? provider.duration / provider.totalDuration
                  : 1.0,
              strokeWidth: isImmersive ? 12 : 10,
              backgroundColor: foregroundColor.withValues(alpha: 0.1),
              valueColor: AlwaysStoppedAnimation<Color>(foregroundColor),
            ),
          ),
          // 时间文字与状态
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: provider.toggleCountUpMode,
                behavior: HitTestBehavior.opaque,
                child: Text(
                  _formatTime(displaySeconds),
                  style: TextStyle(
                    fontSize: isImmersive ? 60 : 54,
                    fontWeight: FontWeight.bold,
                    color: foregroundColor,
                    letterSpacing: 2,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                provider.statusText,
                style: TextStyle(
                  fontSize: isImmersive ? 18 : 16,
                  color: subForegroundColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      );
    } else {
      // Style 1: 纯数字模式
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: provider.toggleCountUpMode,
            behavior: HitTestBehavior.opaque,
            child: FlipClock(
              totalSeconds: displaySeconds,
              style: TextStyle(
                fontSize: isImmersive ? 80 : 64,
                fontWeight: FontWeight.bold,
                color: foregroundColor,
              ),
              backgroundColor: foregroundColor.withValues(alpha: 0.08),
              foregroundColor: foregroundColor,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            provider.statusText,
            style: TextStyle(
              fontSize: isImmersive ? 22 : 18,
              color: subForegroundColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );
    }
  }
}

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
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;

    final m1 = minutes ~/ 10;
    final m2 = minutes % 10;
    final s1 = seconds ~/ 10;
    final s2 = seconds % 10;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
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
    );
  }

  Widget _buildColon(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6.0),
      child: Text(
        ':',
        style: style.copyWith(color: foregroundColor),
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
      _controller.forward(from: 0.0);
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
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Text(
        '$val',
        style: style.copyWith(color: fg, height: 1.0),
      ),
    );
  }

  Widget _buildTopHalf(
    int val,
    double width,
    double height,
  ) {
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

  Widget _buildBottomHalf(
    int val,
    double width,
    double height,
  ) {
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

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final double t = _animation.value;

        if (_oldValue == _newValue || t == 1.0) {
          return SizedBox(
            width: digitWidth,
            height: digitHeight + 1,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildTopHalf(_newValue, digitWidth, digitHeight),
                const SizedBox(height: 1),
                _buildBottomHalf(_newValue, digitWidth, digitHeight),
              ],
            ),
          );
        }

        final Widget backgroundTop =
            _buildTopHalf(_newValue, digitWidth, digitHeight);
        final Widget backgroundBottom =
            _buildBottomHalf(_oldValue, digitWidth, digitHeight);

        return SizedBox(
          width: digitWidth,
          height: digitHeight + 1,
          child: Stack(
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
                  t < 0.5
                      ? Transform(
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
                      : backgroundTop,
                  const SizedBox(height: 1),
                  t >= 0.5
                      ? Transform(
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
                      : backgroundBottom,
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
