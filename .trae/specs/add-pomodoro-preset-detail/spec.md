# 番茄钟预设详情页与手动添加记录 Spec

## Why

当前番茄钟主页的自定义预设卡片只有长按删除和右侧播放按钮，用户无法查看某个预设的累计数据与历史记录，也无法补录一次已完成的专注。参考两款主流番茄钟应用的交互，本需求为每个自定义番茄钟补充「预设详情页」与「添加专注记录页」，形成“预设 → 数据 → 手动补录”的完整闭环。

## What Changes

- 点击番茄钟主页的预设卡片，从屏幕底部滑入一个整页的「预设详情页」（图片 1）。
- 预设详情页展示该预设的名称、单次时长、专注天数、今日时长、总时长，并提供「添加记录」与「开始专注」按钮。
- 预设详情页展示该预设的本周专注柱状图与按日期分组的专注历史。
- 点击「添加记录」从底部滑入「添加专注记录页」（图片 2），填写开始/结束时间后保存一条该预设的已完成记录。
- 保存返回后，预设详情页的数据与历史立即刷新。
- 新增数据层能力：按预设查询专注记录、手动写入专注记录。
- 简化范围（按用户要求）：预设详情页忽略「周 / 月 / 年」Tab 行，固定展示本周视图；添加专注记录页忽略「类型、番茄数、专注笔记」三个选项。

**非目标**：不实现图片 1 右上角的「⋮」更多菜单（无明确功能定义，保持页面无该入口）；不修改现有「专注数据统计」汇总页；不新增 Isar 实体或 Schema 迁移；不做预设编辑功能。

## Impact

- 受影响能力：番茄钟（预设卡片、预设详情、手动补录记录、历史查询）。
- 受影响代码：
  - 页面：`lib/features/pomodoro/pages/pomodoro_page.dart`、新增 `pomodoro_preset_detail_page.dart`、新增 `pomodoro_add_record_page.dart`
  - 卡片：`lib/features/pomodoro/widgets/pomodoro_preset_card.dart`（新增点击回调）
  - 数据层：`lib/features/pomodoro/repositories/pomodoro_record_repository.dart`、`lib/features/pomodoro/services/pomodoro_engine_interfaces.dart`、`lib/features/pomodoro/services/pomodoro_engine.dart`、`lib/features/pomodoro/providers/mixin/pomodoro_engine_getter_mixin.dart`
  - 测试：`test/pomodoro_provider_test.dart`
  - 文档：`docs/version_goal/new_version/goal.md`、`summary.md`
- 数据：复用 `PomodoroRecord.pomodoroId` 索引，无 Schema 变更。

## 设计约定

### 页面跳转与动画

- 打开预设详情页与添加记录页均使用 `Navigator.of(context).push` + `PageRouteBuilder`，页面从 `Offset(0, 1)` 滑到 `Offset.zero` 直至铺满屏幕，返回时向下滑出；时长约 300ms，曲线 `Curves.easeOutCubic` / 反向 `Curves.easeInCubic`，与现有番茄钟全屏页转场风格一致。
- 两个页面均提供静态入口：
  - `PomodoroPresetDetailPage.open(BuildContext context, Pomodoro pomodoro)` → `Future<void>`
  - `PomodoroAddRecordPage.open(BuildContext context, Pomodoro pomodoro)` → `Future<bool?>`（保存成功返回 `true`，直接返回为 `null`/`false`）

### 数据接口（新增）

- `PomodoroRecordRepository`：新增 `Future<List<PomodoroRecord>> getByPomodoroId(int pomodoroId)`，按 `pomodoroId` 过滤，按 `startTime` 倒序返回。
- `PomodoroHistoryQuery` / `PomodoroEngineImpl`：
  - `Future<List<PomodoroRecord>> getPomodoroRecords(int pomodoroId)`（委托仓储方法）。
  - `Future<void> addRecord(PomodoroRecord record)`（写入记录并通知状态变化）。
- `EngineManager`：同步暴露 `getPomodoroRecords(int pomodoroId)` 与 `addRecord(PomodoroRecord record)`，供 `PomodoroProvider` 直接使用。

### 统计口径

- 预设详情页所有统计只统计 `isCompleted == true` 的记录。
- 专注天数：记录 `startTime` 所在自然日的去重数量。
- 今日时长 / 总时长：分钟数求和。
- 时长展示：`< 60` 分钟显示 `Nm`；否则显示 `Nh Mm`（例如 `2023h 42m`，小时不补零）。

### 预设详情页结构（图片 1，忽略周/月/年 Tab）

- AppBar 仅含返回按钮、无标题，背景与页面一致。
- 头部卡片：圆形笑脸图标、预设名称、副标题 `番茄计时 {focusMinutes}m`；三列数据「专注天数 / 今日时长 / 总时长」；底部一行「添加记录」（描边按钮）与「开始专注」（主色按钮）。
- 「开始专注」：调用 `setActivePomodoro(pomodoro)` 后 `start()`，并打开现有全屏计时页（`/pomodoro/timer`）。
- 本周柱状图卡片：左上显示本周累计时长，下方显示 `M月d日 - M月d日` 日期范围；横轴为周一至周日，纵轴从 0 到向上取整到 2 小时倍数的最大值（至少 2h，每 2h 一个刻度）；峰值处绘制红色水平参考线并标注峰值时长；无数据的日期显示为空柱。
- 历史记录：按 `startTime` 日期倒序分组，日期头为 `M月d日`；每条记录显示圆形图标、`HH:mm - HH:mm` 时间区间与右侧 `${durationMinutes}m` 时长；无记录时显示空状态文案。

### 添加专注记录页结构（图片 2，忽略类型/番茄数/专注笔记）

- AppBar：返回按钮 + 标题「添加专注记录」。
- 第一个卡片三行：「专注任务」（只读，显示预设名称）、「开始时间」、「结束时间」（右侧显示日期时间与箭头）。
- 点击开始/结束时间行：依次选择日期与时间（复用 `showDatePicker` 与 `CustomTimePicker`）。
- 默认值：结束时间为当前时间（截断秒），开始时间为结束时间减预设单次时长。
- 底部整宽「保存」按钮：校验结束时间晚于开始时间且时长不少于 1 分钟，否则 SnackBar 提示且不保存；通过校验则写入 `PomodoroRecord(pomodoroId, taskName: 预设名称, categoryName: '自定义番茄钟', startTime, endTime, durationMinutes, isCompleted: true)` 并返回 `true`。

## ADDED Requirements

### Requirement: 预设卡片打开详情页

番茄钟主页的自定义预设卡片 SHALL 支持点击打开对应预设的详情页，并保留原有长按删除与右侧播放按钮行为。

#### Scenario: 点击卡片进入详情
- **WHEN** 用户在番茄钟主页点击某个自定义预设卡片（非右侧播放按钮区域）
- **THEN** 页面从屏幕底部滑入该预设的详情页，直至铺满屏幕

#### Scenario: 点击播放按钮不跳转
- **WHEN** 用户点击卡片右侧的播放/暂停按钮
- **THEN** 只执行原有计时切换逻辑，不打开详情页

### Requirement: 预设详情数据展示

预设详情页 SHALL 展示该预设的单次时长、专注天数、今日时长、总时长与本周柱状图，且不展示周/月/年切换行。

#### Scenario: 有历史数据
- **WHEN** 打开已有专注记录的预设详情页
- **THEN** 头部三列分别展示去重专注天数、今日分钟数、累计时长；本周柱状图按周一至周日展示每日专注分钟数，并展示本周累计时长、日期范围与红色峰值参考线

#### Scenario: 无历史数据
- **WHEN** 打开没有专注记录的预设详情页
- **THEN** 专注天数显示 0、今日时长与总时长显示 0m，柱状图为空柱，历史区域显示空状态文案

### Requirement: 预设详情的历史记录

预设详情页 SHALL 按日期倒序分组展示该预设已完成的专注记录。

#### Scenario: 展示分组记录
- **WHEN** 预设存在多个日期的已完成记录
- **THEN** 页面按日期倒序展示日期头 `M月d日`，每条记录显示 `HH:mm - HH:mm` 与分钟时长，不同预设的记录不会混入

### Requirement: 开始专注

预设详情页 SHALL 提供「开始专注」按钮，激活当前预设并启动计时。

#### Scenario: 开始专注
- **WHEN** 用户点击「开始专注」
- **THEN** 该预设被设为当前激活预设并开始专注计时，同时打开全屏计时页

### Requirement: 手动添加专注记录

系统 SHALL 提供添加专注记录页，仅包含专注任务、开始时间、结束时间与保存操作。

#### Scenario: 保存成功
- **WHEN** 用户选择有效的开始/结束时间并点击保存
- **THEN** 生成一条属于该预设的已完成记录并返回详情页，详情页统计数据与历史列表立即刷新

#### Scenario: 时间非法
- **WHEN** 结束时间不晚于开始时间或时长不足 1 分钟时点击保存
- **THEN** 显示提示信息且不写入记录

## MODIFIED Requirements

无。

## REMOVED Requirements

无。
