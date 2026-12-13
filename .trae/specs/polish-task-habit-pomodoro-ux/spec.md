# 任务 / 习惯 / 番茄钟体验修复 Spec

## Why

用户在同一批日常使用中记录到 5 个体验问题：任务卡片滑动色与习惯卡片不一致、任务过多时列表卡顿、番茄钟「专注完成！」提醒重复、习惯跳过入口不够明确、任务详情页子任务缺少时间与循环信息。这些问题都直接影响高频操作，需要一次性收敛。

## What Changes

- 任务卡片左右滑动的背景色与图标颜色统一为习惯卡片使用的鲜艳蓝 / 红方案（左滑蓝、右滑红、图标白色）。
- 任务列表在渲染层引入分页加载：按「已排序分组的全局顺序」分批放行任务，单次只构建有限数量的任务卡片，滚动到底部或点击「加载更多」时追加下一页。
- 修复番茄钟重复提醒：消除「前台主动通知」与「后台定时通知」两条投递路径的重叠，修复后台补时完成时的误判二次提醒，并修正秒级截断造成的倒计时累计漂移，使界面归零时刻与通知触发时刻一致。
- 习惯跳过功能补齐入口与状态反馈：保留并显式化已有的「右滑跳过」，增加卡片上的「已跳过今天」文案与可发现的跳过入口。
- 任务详情页 `sub_tasks_section` 的每个子任务展示时间信息；子任务存在循环规则时额外显示循环图标。
- **BREAKING** 无。

## Impact

- 影响能力：任务列表渲染、任务卡片滑动交互、番茄钟提醒投递、习惯跳过、任务详情子任务展示。
- 影响代码：
  - `lib/features/tasks/widgets/task/dismissible_task_wrapper.dart`
  - `lib/features/tasks/widgets/task/task_list_view.dart`、`lib/features/tasks/widgets/task_detail/widgets/grouped_task_section.dart`、`lib/features/tasks/pages/task_page.dart`
  - `lib/features/pomodoro/services/pomodoro_session.dart` 及相关测试
  - `lib/features/habits/widgets/habit_card.dart`、`lib/features/habits/pages/habits_page.dart`
  - `lib/features/tasks/widgets/task_detail/widgets/sub_task_section.dart`
  - `docs/version_goal/new_version/goal.md`、`docs/version_goal/new_version/summary.md`
- 数据模型：不新增 Isar 字段；习惯跳过复用已有的 `Habit.isTodaySkipped` 与 `HabitCheckInRecord.isSkip`。

## ADDED Requirements

### Requirement: 任务卡片滑动配色统一

任务卡片的左右滑动背景色 SHALL 与习惯卡片保持一致，使用高饱和的蓝色（左滑）与红色（右滑），图标为白色。

#### Scenario: 左滑完成任务

- **WHEN** 用户在普通任务列表中向左滑动任务卡片
- **THEN** 背景为蓝色并显示勾选图标，图标为白色

#### Scenario: 右滑删除任务

- **WHEN** 用户在普通任务列表中向右滑动任务卡片
- **THEN** 背景为红色并显示删除图标，图标为白色，删除前仍弹出确认对话框

#### Scenario: 垃圾桶清单左滑还原

- **WHEN** 用户在垃圾桶清单中向左滑动任务卡片
- **THEN** 背景同样为蓝色，并显示还原图标

### Requirement: 任务列表分页加载

任务列表 SHALL 按已排序、已分组的全局任务顺序分批渲染，默认单页 20 个任务，避免一次性构建全部任务卡片导致卡顿。

#### Scenario: 首次进入清单

- **WHEN** 用户进入包含大量任务的清单
- **THEN** 列表只构建首屏所需的有限数量任务卡片，其余任务不构建 widget

#### Scenario: 滚动到底部继续加载

- **WHEN** 用户滚动到当前已加载任务的末尾附近
- **THEN** 自动追加下一页任务，保持分组与排序不变

#### Scenario: 手动加载更多

- **WHEN** 用户点击列表底部的「加载更多」入口
- **THEN** 追加下一页任务，并更新剩余数量提示

#### Scenario: 切换清单或视图设置

- **WHEN** 用户切换清单、排序方式、分组方式或可见范围
- **THEN** 分页回到第一页重新开始

#### Scenario: 多选模式

- **WHEN** 用户进入多选模式
- **THEN** 所有任务均可见可选，未加载的任务不被隐藏，避免批量操作遗漏

### Requirement: 番茄钟提醒单次投递

番茄钟阶段完成提醒 SHALL 只投递一次：应用在前台时不注册定时通知、由完成事件即时提醒；应用进入后台时按剩余时长注册定时通知，回到前台时取消定时通知并按墙钟补时。

#### Scenario: 前台自然完成

- **WHEN** 应用保持前台，专注倒计时归零
- **THEN** 只出现一次「专注完成！」提醒

#### Scenario: 后台完成

- **WHEN** 应用处于后台，专注倒计时结束
- **THEN** 由系统定时通知投递一次「专注完成！」；重新打开应用补时完成时不再重复提醒

#### Scenario: 暂停与恢复

- **WHEN** 用户暂停后恢复番茄钟
- **THEN** 待触发通知按新的剩余时长重新注册，且不会残留旧的通知

### Requirement: 子任务时间与循环展示

任务详情页 `sub_tasks_section` 中的每个子任务 SHALL 展示其排期时间；当子任务存在循环规则时，SHALL 额外展示循环图标。

#### Scenario: 有时间的子任务

- **WHEN** 子任务设置了开始时间
- **THEN** 子任务标题下方显示与任务卡片一致格式的时间文本（今天/明天/日期，带具体时间时追及时分）

#### Scenario: 循环子任务

- **WHEN** 子任务存在循环规则
- **THEN** 时间文本右侧显示主题色的循环图标

#### Scenario: 无时间且无循环

- **WHEN** 子任务既没有时间也没有循环规则
- **THEN** 子任务保持现有单行标题展示，不出现空白占位

## MODIFIED Requirements

### Requirement: 习惯跳过

习惯跳过能力 SHALL 在保留现有右滑跳过的基础上，提供更明确的状态反馈与入口。

现状：习惯页卡片已支持右滑跳过（确认后写入 `isTodaySkipped` 与 `isSkip` 记录），日/周/月统计已排除跳过记录，次日重置。

修改后行为：

- 卡片在跳过状态下显示「已跳过今天」文案，并保持置灰表现。
- 任务页「今天」清单的今日习惯区域不再隐藏被跳过的习惯，改为置灰并显示「已跳过」状态。
- 习惯卡片新增显式的「跳过今天」入口（长按或更多操作），与右滑行为等价。

#### Scenario: 通过入口跳过

- **WHEN** 用户在习惯卡片上通过显式入口选择「跳过今天」并确认
- **THEN** 习惯当天标记为已跳过，卡片显示「已跳过今天」，统计不计入完成

#### Scenario: 今日习惯区域查看跳过状态

- **WHEN** 用户在「今天」清单查看今日习惯
- **THEN** 已跳过的习惯仍然显示，但为置灰状态并标注已跳过

## REMOVED Requirements

无。
