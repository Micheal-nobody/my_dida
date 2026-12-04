# 移除任务时区功能 Spec

## Why

任务时间目前需要同时维护 IANA 时区、默认时区、固定/浮动模式和夏令时换算。这些能力让创建、展示、日历投影、重复任务与提醒都要经过多层时区转换，代码复杂且容易产生时间偏移。个人使用场景不需要跨时区语义，统一按设备本地钟表时间处理更简单、更稳定。

## What Changes

- **BREAKING** 任务时间不再保存或使用任何时区信息；`TaskTime` 仅保留开始时间、结束时间和全天标记，所有任务时间都按设备本地钟表时间解释。
- **BREAKING** 删除固定时间/浮动时间两种模式，以及默认任务时区、跟随设备、固定时区、浮动时间开关等设置。
- 删除 `TaskTimezone`、`TaskTimeDomain` 及所有 IANA 时区校验、UTC 与墙上时间换算、夏令时缺口/重复时刻特殊处理。
- 设置页移除「日期与时间」入口与对应对话框。
- 任务 JSON 与滴答 CSV 导入导出不再读写任务时区、浮动时间字段；滴答 CSV 导入忽略 `Timezone`、`Is Floating` 列。
- 移除全天提醒中仅服务于时区消歧的 `preferredUtcOffsetMinutes`。
- **BREAKING** 不做数据迁移：旧任务时间按新的本地钟表语义直接读取，已有任务可能与升级前显示时刻不同。
- 保留本地通知调度所需的 `timezone` / `flutter_timezone` 依赖与 `NotificationService` 中的 `tz.local` 初始化；它不是任务时区，仍用于向操作系统注册本地通知。

## Impact

- Affected specs：任务时间、任务排期、任务提醒、日历投影、智能清单日期归类、设置、数据导入导出。
- Affected code：
  - `lib/features/tasks/models/task_time.dart`、`task.dart`、`task_schedule.dart`、`all_day_reminder.dart`、`notification.dart`、`task_notification_configuration.dart`
  - `lib/features/tasks/models/task_timezone.dart`（删除）
  - `lib/features/tasks/services/task_time_domain.dart`（删除）
  - `lib/features/tasks/services/task_schedule_domain.dart`、`task_schedule_manager.dart`、`task_creation_service.dart`、`task_completion_service.dart`、`task_grouping_service.dart`、`task_reminder_service.dart`
  - `lib/features/tasks/widgets/task_detail/dialogs/task_schedule_editor.dart`、`task_remind_dialog.dart`、`associate_main_task_dialog.dart`
  - `lib/features/tasks/widgets/selectors/date_time_selector.dart`、`lib/features/tasks/widgets/task_detail/widgets/add_task_bottom_sheet.dart`
  - `lib/features/tasks/widgets/task/task_card.dart`、`lib/features/tasks/pages/search_page.dart`、`lib/features/tasks/repositories/task_repository/task_smartTasks_query.dart`
  - `lib/features/calendar/widgets/calendar_all_day_task_section.dart`、`lib/features/calendar/services/task_calendar_projection_service.dart`
  - `lib/features/settings/models/sidebar_config.dart`、`providers/sidebar_config_provider.dart`、`pages/settings_page.dart`、`widgets/settings_preference_dialogs.dart`
  - `lib/features/data_transfer/services/dida_import_service.dart`
  - `lib/core/di/locator.dart`
  - `test/` 下时区相关测试及所有构造 `TaskTime` 的测试
  - `CONTEXT.md`、`docs/database_schema.md`、`docs/version_goal/new_version/goal.md`、`summary.md`

## ADDED Requirements

### Requirement: 设备本地时间语义

系统 SHALL 将任务开始时间与结束时间统一保存和解释为设备本地钟表时间，不再存在按任务或全局配置的时区。

#### Scenario: 创建与展示任务时间

- **WHEN** 用户选择任务日期 2026-08-02 与时间 09:00
- **THEN** 任务保存、卡片、详情、搜索、提醒弹窗和日历均显示为 2026-08-02 09:00，不进行 UTC 或时区换算

#### Scenario: 设备时区变化

- **WHEN** 设备切换时区后重新打开应用
- **THEN** 任务仍显示原来的本地钟表时间，不因设备时区变化而平移

### Requirement: 重复任务按本地钟表时间投影

系统 SHALL 使用存储的本地钟表锚点按重复规则投影下一次发生时间，并保持时间段的本地持续时长；不再处理夏令时缺口或重复时刻。

#### Scenario: 日历型重复

- **WHEN** 每天 09:00 的重复任务完成并生成下一次任务
- **THEN** 下一次任务仍为下一天 09:00

#### Scenario: 时间段重复

- **WHEN** 09:00–10:30 的重复时间段任务生成下一次任务
- **THEN** 下一次任务仍保持 09:00 开始、持续 90 分钟

### Requirement: 提醒按设备本地时间计算

系统 SHALL 在注册提醒时把任务本地钟表时间解释为当前设备本地时区的真实时刻；全天提醒 SHALL 使用配置的提前天数、小时和分钟按设备本地时间计算。

#### Scenario: 定时任务提醒

- **WHEN** 任务开始时间为 2026-08-02 09:00，并设置提前 10 分钟提醒
- **THEN** 提醒在设备本地时间 2026-08-02 08:50 触发

#### Scenario: 应用回到前台

- **WHEN** 应用启动或从后台回到前台
- **THEN** 提醒按当前设备时区重新校准

### Requirement: 无任务时区字段的导入导出

任务 JSON SHALL 不再包含 `timezone` 与 `isFloating` 字段；读取旧 JSON 时 SHALL 忽略这两个字段。滴答 CSV 导入 SHALL 忽略 `Timezone` 与 `Is Floating` 列，并把 `Start Date`、`Due Date` 换算为设备本地钟表时间，不再校验 IANA 时区。

#### Scenario: 导入滴答 CSV

- **WHEN** 导入包含任意 `Timezone` 或 `Is Floating` 值的滴答 CSV
- **THEN** 导入不因时区列报错，任务时间按设备本地钟表时间保存

## MODIFIED Requirements

### Requirement: 任务时间模型

`TaskTime` SHALL 只包含开始时间、结束时间与 `isAllDay`。合法组合保持不变：无排期不含开始和结束时间；时间点任务只含开始时间；时间段同时包含开始和结束时间。校验只保留结束时间不能脱离开始时间、结束时间必须晚于开始时间、全天结束日期不能早于开始日期。

### Requirement: 设置页

设置页 SHALL 移除「日期与时间」入口及默认时区/浮动时间对话框，`SidebarConfig` 不再保存任务时区、设备时区或浮动时间配置。

### Requirement: 日历拖拽与日期归类

日历拖拽、跨日判断、日期重叠和智能清单归类 SHALL 直接使用任务存储的本地钟表时间，不再按任务时区换算。

### Requirement: 数据持久化说明

`docs/database_schema.md` SHALL 明确记录本次移除 `TaskTime.timezone`、`TaskTime.isFloating`、`SidebarConfig` 任务时区字段与 `Notification.preferredUtcOffsetMinutes` 为不兼容变更，不提供迁移。

## REMOVED Requirements

### Requirement: 任务时区

**Reason**: 个人使用场景不需要跨时区语义，任务时区是时间偏移问题的主要来源。

**Migration**: 不迁移；旧任务时间直接按设备本地钟表时间读取。

### Requirement: 固定时间与浮动时间

**Reason**: 两种模式只用于区分是否随时区换算；时区移除后不再有意义。

**Migration**: 不迁移；统一按设备本地钟表时间处理。

### Requirement: 默认任务时区设置

**Reason**: 新任务不再需要默认时区。

**Migration**: 删除设置项与配置字段，用户无需选择。

### Requirement: 全天提醒时区偏移偏好

**Reason**: `preferredUtcOffsetMinutes` 只用于任务时区下的夏令时重复时刻消歧。

**Migration**: 删除字段；全天提醒按设备本地时间计算。
