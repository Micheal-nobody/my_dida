# Tasks

- [x] Task 1: 将本次精简任务纳入当前版本目标
  - [x] 在 `docs/version_goal/new_version/goal.md` 的「直接任务」中加入“移除任务时区、默认时区与浮动/固定时间设置，统一按设备本地时间处理”，并删除或调整已不再成立的时区相关目标与验收描述
  - [x] 不提前向 `summary.md` 写入未完成内容

- [x] Task 2: 简化任务时间模型与持久化
  - [x] 从 `TaskTime` 删除 `timezone`、`isFloating`、`TaskTimeMode`、`mode`、`fromWallClock`，只保留开始时间、结束时间、`isAllDay`，构造时统一按本地钟表时间编码
  - [x] 保留并简化校验：结束时间不能脱离开始时间、结束时间必须晚于开始时间、全天结束日期不能早于开始日期
  - [x] 更新 `Task.fromJson`/`toJson`：不再读写 `timezone`、`isFloating`，读取旧 JSON 时忽略这两个字段
  - [x] 简化 `TaskSchedule.unscheduled()`，移除时区参数
  - [x] 运行 `dart run build_runner build --delete-conflicting-outputs` 重新生成 Isar 代码

- [x] Task 3: 删除时区领域层并简化排期服务
  - [x] 删除 `lib/features/tasks/models/task_timezone.dart`
  - [x] 删除 `lib/features/tasks/services/task_time_domain.dart`，把仍需要的排期异常迁入排期领域文件
  - [x] 简化 `TaskScheduleDomain`：墙上时间锚点、时间段、拖拽、重复投影、跨日与重叠判断直接使用存储值，不再依赖时区换算
  - [x] 简化 `TaskScheduleManager`：移除 IANA 时区校验，改用 `TaskTime.validate()`
  - [x] 简化 `TaskCreationService`：移除 `TaskCreationIntent`、默认时区、浮动时间与时间换算，直接按传入排期创建任务，并更新 `lib` 内调用点
  - [x] 简化 `TaskCompletionService`：下一次重复任务直接基于本地墙上锚点计算，不再分支处理固定/浮动模式
  - [x] 简化 `TaskGroupingService`：移除时区参数

- [x] Task 4: 清理任务时间编辑与展示界面
  - [x] 简化 `TaskScheduleEditor`：移除 `timezoneForEdit`、时区换算、`useFloatingTime` 参数与墙上时间解析，选择结果直接写入本地时间
  - [x] 简化 `DateTimeSelector`：移除默认时区读取与固定时间换算
  - [x] 更新 `AddTaskBottomSheet`：移除默认时区读取与已无用的 `getDateDisplayText`
  - [x] 检查 `task_remind_dialog.dart`、`associate_main_task_dialog.dart`、`search_page.dart`、`task_card.dart`，确保只依赖简化后的 `TaskScheduleDomain` API
  - [x] 更新 `calendar_all_day_task_section.dart`，创建全天任务时不再传时区
  - [x] 检查 `task_calendar_projection_service.dart` 与日历拖拽逻辑直接使用本地墙上时间

- [x] Task 5: 移除设置页任务时区配置
  - [x] 从 `SidebarConfig` 删除 `DefaultTaskTimezoneMode`、`defaultTaskTimezoneMode`、`fixedTaskTimezone`、`initialDeviceTimezone`、`useFloatingTaskTime`
  - [x] 从 `SidebarConfigProvider` 删除设备时区读取、默认时区解析/更新、浮动时间切换及相关字段写入
  - [x] 删除设置页「日期与时间」入口及 `showTaskTimezoneDialog`、确认弹窗和 UTC 偏移格式化代码
  - [x] 更新 `lib/core/di/locator.dart` 中 `SidebarConfigProvider` 与 `TaskCreationService` 的构造参数

- [x] Task 6: 清理提醒与数据导入中的任务时区
  - [x] `TaskReminderService`：移除 `TaskTimeDomain`，定时提醒按设备本地墙上时间减偏移计算，全天提醒按设备本地时间计算
  - [x] 从 `Notification`、`TaskNotificationConfiguration`、`AllDayReminder`、`Task`、`TaskSchedule`、`TaskCompletionService` 删除 `preferredUtcOffsetMinutes`
  - [x] 简化 `DidaImportService`：删除 `TaskTimezone`、`TaskTimeDomain` 与 IANA 校验，忽略 `Timezone`、`Is Floating` 列，把开始/结束时间换算为设备本地钟表时间
  - [x] 确认 `NotificationService` 保留 `flutter_timezone`、`timezone` 与 `tz.local`，不误删本地通知所需能力
  - [x] 重新运行 `dart run build_runner build --delete-conflicting-outputs`

- [x] Task 7: 更新与新增测试
  - [x] 删除或重写 `test/unit/default_task_timezone_test.dart`、`test/unit/task_time_domain_test.dart`、`test/features/tasks/widgets/task_timezone_rendering_test.dart`
  - [x] 更新 `test/test_support/task_test_harness.dart`，移除默认时区与浮动时间注入及 `TaskCreationIntent`
  - [x] 更新所有构造 `TaskTime` 的测试，移除 `timezone`、`isFloating`、`fromWallClock`、`TaskTimeMode`
  - [x] 重写 `task_schedule_domain_test.dart`、`task_schedule_editor_adapter_test.dart`、`task_schedule_lifecycle_test.dart`、`task_reminder_time_experience_test.dart` 等测试，覆盖本地钟表时间、重复投影、提醒触发与无时区 JSON 往返
  - [x] 补充测试：设备本地时间创建/展示、全天任务、时间段任务、重复任务下一次发生、定时与全天提醒触发时刻

- [x] Task 8: 更新文档与完成摘要
  - [x] 更新 `CONTEXT.md` 中「任务时间」「任务排期」「重复任务」术语，删除时区、浮动/固定时间与夏令时描述
  - [x] 在 `docs/database_schema.md` 记录移除任务时区字段、`SidebarConfig` 时区字段与 `preferredUtcOffsetMinutes` 为不兼容变更，不提供迁移
  - [x] 在 `docs/version_goal/new_version/summary.md` 增加用户可感知的变化说明
  - [x] 确认 `goal.md` 中不再保留已完成的时区目标

- [x] Task 9: 生成代码并验证
  - [x] 运行 `dart run build_runner build --delete-conflicting-outputs`
  - [x] 运行 `dart format .`
  - [x] 运行 `flutter analyze`
  - [x] 运行 `flutter test`
  - [x] 全局搜索 `TaskTimezone`、`TaskTimeDomain`、`timezone`、`isFloating`、`TaskTimeMode`、`preferredUtcOffsetMinutes`、`浮动时间`、`任务时区`，确认仅保留本地通知调度所需的 `tz.local` 相关代码

# Task Dependencies

- Task 2 依赖 Task 1
- Task 3 依赖 Task 2
- Task 4 依赖 Task 2、Task 3
- Task 5 依赖 Task 2
- Task 6 依赖 Task 2、Task 3
- Task 7 依赖 Task 2 至 Task 6
- Task 8 可在 Task 7 期间并行进行，但最终摘要依赖实现完成
- Task 9 依赖 Task 2 至 Task 8
