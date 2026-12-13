import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/core/ui/app_message_service.dart';
import 'package:my_dida/features/tasks/services/task_notification_navigation_service.dart';
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    TaskNotificationNavigationService? navigationService,
    AppMessageService? messageService,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _navigationService =
           navigationService ?? getIt<TaskNotificationNavigationService>(),
       _messageService = messageService ?? getIt<AppMessageService>();

  static const String taskReminderChannelId = 'task_reminders';
  static const String taskReminderChannelName = '任务提醒';
  static const String taskReminderChannelDescription = '根据任务时间触发的提醒通知';

  final FlutterLocalNotificationsPlugin _plugin;
  final TaskNotificationNavigationService _navigationService;
  final AppMessageService _messageService;

  bool _initialized = false;

  FlutterLocalNotificationsPlugin get plugin => _plugin;

  /// 立即展示一条通知。单独抽成方法便于测试替身覆盖。
  Future<void> showNotification({
    required int id,
    required String title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) => _plugin.show(
    id: id,
    title: title,
    body: body,
    notificationDetails: notificationDetails,
    payload: payload,
  );

  /// 取消指定通知。单独抽成方法便于测试替身覆盖。
  Future<void> cancelNotification({required int id, String? tag}) =>
      _plugin.cancel(id: id, tag: tag);

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await _plugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: _onDidReceiveNotificationResponse,
    );

    // 清理旧版本番茄钟使用的固定通知 ID；新版本从 Notification 集合分配 ID。
    await _plugin.cancel(id: 888);

    await _createAndroidChannel();
    await _consumeLaunchNotification();
    _initialized = true;
  }

  Future<bool> ensureNotificationPermission() async {
    final androidPlugin = _androidPlugin;
    if (androidPlugin == null) {
      return true;
    }

    final isEnabled = await androidPlugin.areNotificationsEnabled() ?? true;
    if (isEnabled) {
      return true;
    }

    final granted = await requestNotificationPermission();
    if (!granted) {
      _messageService.showWarning('通知权限未开启，任务提醒不会发送');
    }
    return granted;
  }

  Future<bool> requestNotificationPermission() async {
    final androidPlugin = _androidPlugin;
    if (androidPlugin == null) {
      return true;
    }

    return await androidPlugin.requestNotificationsPermission() ?? false;
  }

  Future<bool> canScheduleExactAlarms() async {
    final androidPlugin = _androidPlugin;
    if (androidPlugin == null) {
      return false;
    }

    return await androidPlugin.canScheduleExactNotifications() ?? false;
  }

  Future<bool> requestExactAlarmPermission() async {
    final androidPlugin = _androidPlugin;
    if (androidPlugin == null) {
      return false;
    }

    return await androidPlugin.requestExactAlarmsPermission() ?? false;
  }

  Future<AndroidScheduleMode> resolveScheduleMode() async {
    if (await canScheduleExactAlarms()) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }

    final granted = await requestExactAlarmPermission();
    if (granted) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }

    _messageService.showInfo('未授予精确闹钟权限，提醒将以非精确方式发送');
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  NotificationDetails buildTaskReminderNotificationDetails() =>
      const NotificationDetails(
        android: AndroidNotificationDetails(
          taskReminderChannelId,
          taskReminderChannelName,
          channelDescription: taskReminderChannelDescription,
          importance: Importance.max,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.public,
          icon: '@mipmap/ic_launcher',
        ),
      );

  /// 在 Android 上调度一个使用本地时间的通知。
  Future<void> scheduleNotification({
    required int id,
    required String title,
    String? body,
    required DateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    String? payload,
  }) async {
    final androidPlugin = _androidPlugin;
    final androidDetails = notificationDetails.android;
    if (androidPlugin == null || androidDetails == null) {
      return;
    }

    await androidPlugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      // 以 UTC 时区传递绝对时刻，原生侧按同一时区还原触发时间。
      scheduledDate: tz.TZDateTime.from(scheduledDate, tz.UTC),
      notificationDetails: androidDetails,
      scheduleMode: androidScheduleMode,
      payload: payload,
    );
  }

  Future<void> _createAndroidChannel() async {
    await _androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        taskReminderChannelId,
        taskReminderChannelName,
        description: taskReminderChannelDescription,
        importance: Importance.max,
      ),
    );
  }

  Future<void> _consumeLaunchNotification() async {
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    final response = launchDetails?.notificationResponse;
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      _handleNotificationPayload(response?.payload);
    }
  }

  void _onDidReceiveNotificationResponse(NotificationResponse response) {
    _handleNotificationPayload(response.payload);
  }

  void _handleNotificationPayload(String? payload) {
    final value = payload ?? '';
    final parts = value.split(':');
    final taskId = parts.length == 3 && parts.first == 'task'
        ? int.tryParse(parts[1])
        : int.tryParse(value);
    if (taskId == null) {
      return;
    }

    _navigationService.openTask(taskId);
  }

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
}
