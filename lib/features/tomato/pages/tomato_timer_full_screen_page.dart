import 'package:flutter/material.dart';
import 'package:my_dida/core/themes/theme_provider.dart';
import 'package:my_dida/features/tomato/providers/tomato_provider.dart';
import 'package:my_dida/features/tomato/widgets/timer_clock_display.dart';
import 'package:my_dida/features/tomato/widgets/timer_controls.dart';
import 'package:my_dida/features/tomato/widgets/timer_quick_presets.dart';
import 'package:my_dida/features/tomato/widgets/timer_task_header.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class TomatoTimerFullScreenPage extends StatefulWidget {
  const TomatoTimerFullScreenPage({super.key});

  @override
  State<TomatoTimerFullScreenPage> createState() =>
      _TomatoTimerFullScreenPageState();
}

enum TimerThemeMode { white, black, immersive }

class _TomatoTimerFullScreenPageState extends State<TomatoTimerFullScreenPage> {
  bool _isWakelockEnabled = false;
  TimerThemeMode _currentMode = TimerThemeMode.white;
  late PageController _immersivePageController;
  int _immersivePageIndex = 0;

  @override
  void initState() {
    super.initState();
    final provider = context.read<TomatoProvider>();
    _isWakelockEnabled = provider.isWakelockEnabled;
    _immersivePageIndex = provider.immersivePageIndex;
    _immersivePageController = PageController(initialPage: _immersivePageIndex);

    if (_isWakelockEnabled) {
      WakelockPlus.enable();
    }
  }

  @override
  void dispose() {
    _immersivePageController.dispose();
    if (_isWakelockEnabled) {
      WakelockPlus.disable();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TomatoProvider>();
    final colorTheme = context.theme;

    final isWhiteMode = _currentMode == TimerThemeMode.white;
    final isImmersiveMode = _currentMode == TimerThemeMode.immersive;

    final backgroundColor = isWhiteMode ? colorTheme.background : Colors.black;
    final foregroundColor = isWhiteMode ? colorTheme.textPrimary : Colors.white;
    final subForegroundColor = isWhiteMode
        ? colorTheme.textSecondary
        : Colors.grey.shade600;
    final buttonBgColor = isWhiteMode
        ? colorTheme.cardTagBackground
        : Colors.grey.shade900;
    final buttonTextColor = isWhiteMode ? colorTheme.textPrimary : Colors.white;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: isImmersiveMode
          ? null
          : AppBar(
              leading: IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: foregroundColor,
                ),
                onPressed: () {
                  if (isWhiteMode) {
                    Navigator.of(context).pop();
                  } else {
                    setState(() {
                      _currentMode = TimerThemeMode.white;
                    });
                  }
                },
              ),
              title: Text(
                provider.activeCustomTomato != null
                    ? '番茄钟: ${provider.activeCustomTomato!.name}'
                    : '番茄专注',
                style: TextStyle(
                  color: foregroundColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              actions: [
                IconButton(
                  icon: Icon(
                    provider.countUpMode
                        ? Icons.arrow_circle_up_rounded
                        : Icons.arrow_circle_down_rounded,
                    color: foregroundColor,
                  ),
                  tooltip: provider.countUpMode ? '切换为倒计时' : '切换为正计时',
                  onPressed: () {
                    provider.toggleCountUpMode();
                  },
                ),
                IconButton(
                  icon: Icon(
                    _isWakelockEnabled
                        ? Icons.lightbulb
                        : Icons.lightbulb_outline,
                    color: _isWakelockEnabled ? Colors.yellow : foregroundColor,
                  ),
                  tooltip: '屏幕常亮',
                  onPressed: () async {
                    final newVal = !_isWakelockEnabled;
                    setState(() {
                      _isWakelockEnabled = newVal;
                    });
                    provider.updateWakelockEnabled(newVal);
                    if (newVal) {
                      await WakelockPlus.enable();
                    } else {
                      await WakelockPlus.disable();
                    }
                  },
                ),
              ],
              backgroundColor: Colors.transparent,
              elevation: 0,
            ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          setState(() {
            if (_currentMode == TimerThemeMode.white) {
              _currentMode = TimerThemeMode.black;
            } else if (_currentMode == TimerThemeMode.black) {
              _currentMode = TimerThemeMode.immersive;
              _immersivePageController = PageController(
                initialPage: _immersivePageIndex,
              );
            } else {
              _currentMode = TimerThemeMode.black;
            }
          });
        },
        child: SafeArea(
          child: isImmersiveMode
              ? PageView(
                  controller: _immersivePageController,
                  onPageChanged: (index) {
                    setState(() {
                      _immersivePageIndex = index;
                    });
                    provider.updateImmersivePageIndex(index);
                  },
                  children: [
                    Center(
                      child: TimerClockDisplay(
                        styleIndex: 0,
                        isImmersive: true,
                        foregroundColor: foregroundColor,
                        subForegroundColor: subForegroundColor,
                      ),
                    ),
                    Center(
                      child: TimerClockDisplay(
                        styleIndex: 1,
                        isImmersive: true,
                        foregroundColor: foregroundColor,
                        subForegroundColor: subForegroundColor,
                      ),
                    ),
                  ],
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24.0,
                    vertical: 12.0,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // 1. 顶部关联区域
                      TimerTaskHeader(
                        foregroundColor: foregroundColor,
                        subForegroundColor: subForegroundColor,
                      ),

                      // 2. 中间大圆形计时器 (计时区域)
                      TimerClockDisplay(
                        styleIndex: 0,
                        isImmersive: false,
                        foregroundColor: foregroundColor,
                        subForegroundColor: subForegroundColor,
                      ),

                      // 3. 快捷时间设定区 + 周期小圆圈
                      TimerQuickPresets(
                        foregroundColor: foregroundColor,
                        buttonBgColor: buttonBgColor,
                        buttonTextColor: buttonTextColor,
                      ),

                      // 4. 底部主控制区
                      TimerControls(
                        backgroundColor: backgroundColor,
                        foregroundColor: foregroundColor,
                        buttonBgColor: buttonBgColor,
                        isWhiteMode: isWhiteMode,
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
