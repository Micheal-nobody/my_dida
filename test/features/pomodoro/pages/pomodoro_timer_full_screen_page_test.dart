import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/pomodoro/pages/pomodoro_timer_full_screen_page.dart';

void main() {
  test('普通模式必须使用完全不透明的白色背景', () {
    expect(timerDefaultBackgroundColor.a, 1.0);
    expect(timerDefaultBackgroundColor.r, 1.0);
    expect(timerDefaultBackgroundColor.g, 1.0);
    expect(timerDefaultBackgroundColor.b, 1.0);
  });
}
