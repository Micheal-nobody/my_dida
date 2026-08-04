import 'dart:async';

Function(T) debounce<T>(int delayMs, void Function(T args) callback) {
  Timer? timer;
  return (T args) {
    timer?.cancel();
    timer = Timer(Duration(milliseconds: delayMs), () => callback(args));
  };
}
