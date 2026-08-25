import 'dart:async';

import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/router/go_router.dart';
import 'package:my_dida/features/tasks/services/active_reminder_manager.dart';
import 'package:my_dida/features/tasks/widgets/task_detail/dialogs/task_remind_dialog.dart';

class ActiveReminderMessageService {
  ActiveReminderMessageService({ActiveReminderManager? reminderManager})
    : _reminderManager = reminderManager ?? getIt<ActiveReminderManager>();

  final ActiveReminderManager _reminderManager;
  StreamSubscription<TaskReminderTrigger>? _subscription;
  final List<TaskReminderTrigger> _queue = [];
  bool _showing = false;

  /// 显式的初始化方法，在依赖注入配置完毕后手动调用
  void initialize() {
    _subscription?.cancel();
    _subscription = _reminderManager.reminderTriggers.listen((trigger) {
      final duplicate = _queue.any(
        (item) =>
            item.plan.notificationId == trigger.plan.notificationId &&
            item.plan.triggerAt == trigger.plan.triggerAt,
      );
      if (!duplicate) _queue.add(trigger);
      _drain();
    });
  }

  Future<void> _drain() async {
    if (_showing || _queue.isEmpty) return;
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;
    _showing = true;
    final trigger = _queue.removeAt(0);
    final action = await TaskRemindDialog.show(context, trigger.task);
    if (action == TaskRemindAction.completed) {
      _queue.removeWhere((item) => item.task.id == trigger.task.id);
    }
    _showing = false;
    await _drain();
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
  }
}
