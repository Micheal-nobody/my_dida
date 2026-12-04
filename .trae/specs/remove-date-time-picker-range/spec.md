# 移除日期时间选择器时间段能力 Spec

## Why

`CustomDateTimePicker` 同时维护单日期与时间段两套状态、Tab 和归一化逻辑，增加了排期编辑复杂度。本次移除选择器中的时间段能力，仅保留单日期、可选时间点、重复与提醒设置。

## What Changes

- 删除“时间段”Tab、`TimeSlotTabWidget` 引用、`TabController` / `TabBarView` 及时间段归一化逻辑；页面直接展示 `CalendarWidget`。
- **BREAKING**（仅内部 API）：从 `CustomDateTimePickerValue` 删除时间段专用字段 `startDate`、`endDate`、`endTime`、`isAllDay`、`isRange`，以及对应构造参数和 `copyWith` 参数。
- 保留 `selectedDate`、`startTime`、`rrule`、`isTimeOnlyDate`、提醒与通知字段；无具体时间点即表示全天单点排期。
- 适配 `TaskScheduleEditor` 与 `TaskDateTimePicker`，选择器确认后只产出单点或全天排期，不再产出结束时间。
- 更新相关单元测试，在 `goal.md` 纳入本任务，完成后更新 `summary.md`。
- 单独列出移除后不再被引用的 `time_slot_tab_widget.dart` 等残留项，不在本次擅自删除文件。

## Impact

- Affected specs: 任务排期编辑、通用日期时间选择器
- Affected code:
  - `lib/shared/widgets/datetime/custom_date_time_picker.dart`
  - `lib/features/tasks/widgets/task_detail/dialogs/task_schedule_editor.dart`
  - `lib/features/tasks/widgets/task_detail/dialogs/task_date_time_picker.dart`
  - `test/unit/custom_date_time_picker_test.dart`
  - `test/unit/task_schedule_editor_adapter_test.dart`
  - `docs/version_goal/new_version/goal.md`、`docs/version_goal/new_version/summary.md`
- Out of scope: 不删除任务领域模型中的时间段数据结构与既有持久化数据，不删除独立的 `time_slot_tab_widget.dart` 文件。

## ADDED Requirements

### Requirement: 单日期排期选择

系统 SHALL 在日期时间选择器中直接提供单日期选择，并支持可选时间点、重复、提醒和通知设置，不再提供时间段入口。

#### Scenario: 打开选择器

- **WHEN** 用户打开任务日期时间选择器
- **THEN** 页面仅显示“日期”标题与日历内容，不显示“时间段”文本、Tab 或切换入口

#### Scenario: 保存时间点排期

- **WHEN** 用户选择日期与具体时间并确认
- **THEN** 返回所选 `selectedDate` 与 `startTime`，保留重复和提醒设置，任务排期不包含结束时间

#### Scenario: 保存全天排期

- **WHEN** 用户选择日期但未选择具体时间并确认
- **THEN** 任务按全天单点排期保存，不包含结束时间

#### Scenario: 清除排期

- **WHEN** 用户点击“清除”
- **THEN** 选择器返回空值状态，任务排期、重复和提醒按现有清除逻辑清空

## MODIFIED Requirements

### Requirement: 编辑既有时间段任务

系统 SHALL 在打开既有时间段任务时仅以开始日期和开始时间初始化单日期选择器；用户确认后保存为单点或全天排期，取消则不修改原任务。

#### Scenario: 确认编辑

- **WHEN** 用户打开既有时间段任务并直接确认或修改后确认
- **THEN** 新排期保留开始侧信息，不再保留结束日期或结束时间

#### Scenario: 取消编辑

- **WHEN** 用户关闭选择器而未确认
- **THEN** 原任务的时间段数据保持不变

## REMOVED Requirements

### Requirement: 时间段排期编辑

**Reason**: 简化日期时间选择器，仅支持单日期与可选时间点。

**Migration**: 无需数据库迁移；既有数据不由本次变更批量改写。选择器内部范围字段及范围结果不再保留，调用方改为消费单点排期结果。
