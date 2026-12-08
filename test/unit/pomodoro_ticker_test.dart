import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/pomodoro/models/pomodoro_ticker.dart';

void main() {
  group('TomatoTicker 状态流转与边界测试', () {
    test('初始状态校验', () {
      final ticker = PomodoroTicker();
      expect(ticker.status, PomodoroStatus.idle);
      expect(ticker.duration, 25 * 60);
      expect(ticker.isRunning, false);
      expect(ticker.isPaused, false);
    });

    test('手动调节快速切换时间段', () {
      final ticker = PomodoroTicker();

      ticker.selectShortBreak();
      expect(ticker.status, PomodoroStatus.shortBreak);
      expect(ticker.duration, 5 * 60);

      ticker.selectLongBreak();
      expect(ticker.status, PomodoroStatus.longBreak);
      expect(ticker.duration, 15 * 60);

      ticker.selectFocus();
      expect(ticker.status, PomodoroStatus.idle);
      expect(ticker.duration, 25 * 60);
    });

    test('状态控制流（启动、暂停、继续、滴答减少时间）', () {
      final ticker = PomodoroTicker();

      ticker.start();
      expect(ticker.status, PomodoroStatus.focus);
      expect(ticker.isRunning, true);
      expect(ticker.isPaused, false);

      ticker.pause();
      expect(ticker.isPaused, true);

      ticker.resume();
      expect(ticker.isPaused, false);

      ticker.tick(10);
      expect(ticker.duration, 25 * 60 - 10);
    });

    test(
      '使用自定义 TimeProvider 和 tick() 快速跑完 25分钟 专注，触发 FocusCompleteEvent 转换到短休状态',
      () async {
        DateTime mockTime = DateTime(2026, 6, 19, 10);

        final ticker = PomodoroTicker(currentTimeProvider: () => mockTime);

        ticker.start();

        final List<PomodoroEvent> receivedEvents = [];
        final subscription = ticker.eventStream.listen(receivedEvents.add);

        // 模拟时钟快进 25 分钟
        mockTime = mockTime.add(const Duration(minutes: 25));

        // 手动触发一次 tick，走完剩余 25 分钟的秒数
        ticker.tick(25 * 60);

        // 验证状态机已经流转为短休，但会等待用户确认后才开始
        expect(ticker.status, PomodoroStatus.shortBreak);
        expect(ticker.isRunning, false);
        expect(ticker.awaitingNextPhase, true);
        expect(ticker.duration, 5 * 60);

        // 用户确认后才开始休息
        ticker.start();
        expect(ticker.isRunning, true);
        expect(ticker.awaitingNextPhase, false);
        expect(ticker.duration, 5 * 60);

        // 校验派发了专注完成事件
        final completeEvents = receivedEvents
            .whereType<PomodoroFocusCompleteEvent>();
        expect(completeEvents.length, 1);

        final event = completeEvents.first;
        expect(event.durationMinutes, 25);
        expect(event.startTime, DateTime(2026, 6, 19, 10));
        expect(event.endTime, DateTime(2026, 6, 19, 10, 25));

        await subscription.cancel();
      },
    );

    test('多次专注循环后自动流转为长休，并在长休结束后重置循环', () {
      final ticker = PomodoroTicker(
        longBreakInterval: 2, // 设长休间隔为 2 次专注
      );

      // 第一轮专注
      ticker.start();
      ticker.tick(25 * 60);
      expect(ticker.status, PomodoroStatus.shortBreak);
      expect(ticker.completedPomodoroCount, 1);

      // 短休
      ticker.start();
      ticker.tick(5 * 60);
      expect(ticker.status, PomodoroStatus.idle);

      // 第二轮专注
      ticker.start();
      ticker.tick(25 * 60);

      // 完成第 2 次专注后，应该自动流转到长休状态，并且重置 completedPomodoroCount
      expect(ticker.status, PomodoroStatus.longBreak);
      expect(ticker.completedPomodoroCount, 0);
      expect(ticker.duration, 15 * 60);
    });

    test('中途放弃专注，触发 TomatoAbandonEvent', () async {
      DateTime mockTime = DateTime(2026, 6, 19, 10);
      final ticker = PomodoroTicker(currentTimeProvider: () => mockTime);

      ticker.start();

      final List<PomodoroEvent> receivedEvents = [];
      final subscription = ticker.eventStream.listen(receivedEvents.add);

      // 专注进行了 10 分钟
      mockTime = mockTime.add(const Duration(minutes: 10));
      ticker.abandon();

      expect(ticker.status, PomodoroStatus.idle);
      expect(ticker.isRunning, false);
      expect(ticker.startTime, null);

      // 验证收到了放弃事件，且时长计算准确
      final abandonEvents = receivedEvents.whereType<PomodoroAbandonEvent>();
      expect(abandonEvents.length, 1);

      final event = abandonEvents.first;
      expect(event.durationMinutes, 10);
      expect(event.startTime, DateTime(2026, 6, 19, 10));
      expect(event.endTime, DateTime(2026, 6, 19, 10, 10));

      await subscription.cancel();
    });

    test('提前结束专注，按实际时长记为完成并回到准备专注', () async {
      DateTime mockTime = DateTime(2026, 6, 19, 10);
      final ticker = PomodoroTicker(currentTimeProvider: () => mockTime);

      ticker.start();

      final List<PomodoroEvent> receivedEvents = [];
      final subscription = ticker.eventStream.listen(receivedEvents.add);

      // 专注进行了 10 分钟后主动提前结束
      mockTime = mockTime.add(const Duration(minutes: 10));
      ticker.finishFocusEarly();

      expect(ticker.status, PomodoroStatus.idle);
      expect(ticker.isRunning, false);
      expect(ticker.startTime, null);
      expect(ticker.awaitingNextPhase, false);
      expect(ticker.completedPomodoroCount, 1);
      expect(ticker.duration, 25 * 60);

      final completeEvents = receivedEvents
          .whereType<PomodoroFocusCompleteEvent>();
      expect(completeEvents.length, 1);

      final event = completeEvents.first;
      expect(event.isEarly, true);
      expect(event.durationMinutes, 10);
      expect(event.startTime, DateTime(2026, 6, 19, 10));
      expect(event.endTime, DateTime(2026, 6, 19, 10, 10));

      await subscription.cancel();
    });

    test('在运行中更新设置，不应重置当前状态与计时，新设置应在下个阶段生效', () {
      final ticker = PomodoroTicker();

      ticker.start();
      expect(ticker.status, PomodoroStatus.focus);
      expect(ticker.duration, 25 * 60);

      // 运行中更新设置
      ticker.updateSettings(focusMin: 30, shortMin: 10);

      // 当前状态和剩余时间不应改变
      expect(ticker.status, PomodoroStatus.focus);
      expect(ticker.duration, 25 * 60);

      // 滴答走完当前专注
      ticker.tick(25 * 60);

      // 自动流转为短休，且使用的是新的短休时长 10 分钟
      expect(ticker.status, PomodoroStatus.shortBreak);
      expect(ticker.duration, 10 * 60);
    });
  });
}
