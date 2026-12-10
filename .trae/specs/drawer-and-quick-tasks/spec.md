# my_dida - Drawer & 快捷任务体验优化

## Overview
- **Summary**: 针对 Drawer 侧栏、习惯模块、任务创建面板、子任务排序、番茄钟休息阶段交互、分组标题布局等多个零散 UI 与功能细节的一次集中打磨，共 9 项变更。
- **Purpose**: 改善个人使用体验——减少视觉拥挤、降低重复操作成本、让行为更直观。
- **Target Users**: 应用使用者（单人自用）。

## Goals
- Drawer 各模块之间有清晰的视觉分组感。
- 习惯创建允许无提醒时间，且默认不填。
- "今天"清单同时显示今日习惯。
- GroupedTaskSection 数字徽章紧挨展开/收起图标。
- 番茄钟休息阶段点击预设卡可跳过休息直接开启新一轮。
- AddTaskBottomSheet 名称支持多行，回车创建后面板原地保留仅清空。
- 子任务按可见范围过滤并保持"先未完成后完成"排序。
- 主任务链接移到详情页更合理的位置。

## Non-Goals
- 不涉及数据迁移；现有 habit 已保存的 remindTime 保持不变。
- 不改变 TaskVisibleRange 的枚举值或整体过滤架构。
- 不新增习惯通知逻辑；无 remindTime 的习惯不发送提醒。

## Background & Context
- 项目为 Flutter + Isar + Provider 架构，个人自用。
- Drawer 结构：`TodoDrawer` → `DrawerHeaderSection` / `DrawerBodySection` / `DrawerFooterSection`；Body 内部通过条件渲染 SmartList / Inbox / Tags / CustomLists / Filters。
- Habit 模型的 `remindTime` 字段当前是非空 `DateTime`；创建时默认取当前时间。
- `TaskListView` 当前只渲染 Task，虽然 `TaskPage` 已持有 `HabitProvider`，但未在列表中展示。
- `GroupedTaskSection` 的 ExpansionTile title 行当前布局为 `[标题] [数字徽章]`，trailing 由 ExpansionTile 自动渲染 chevron。
- AddTaskBottomSheet 的 onSubmitted 已调用 `_addTaskAndContinue()`（原地保留+清空），只需确认行为；name TextField 未设置 `maxLines` 导致无法多行。
- `SubTaskSection._orderedSubTasks` 只在 `visibleRange == all` 时排序，其它范围既不排序也不过滤子任务。
- 父任务当前显示在描述上方，需要上移到 TaskDetailHeader 内任务时间和任务名之间。

## Functional Requirements
- **FR-1**: Drawer 中 DrawerHeaderSection、SmartListSubSection、CustomListSubSection 之间各自保有独立的视觉间隔。
- **FR-2**: Habit 实体的 remindTime 可为空；HabitFormDialog 创建新习惯时默认不预设时间；编辑时原 remindTime 为空则保留空；空提醒时间的习惯不发送通知。
- **FR-3**: 当前清单为"今天"时，TaskListView 或其外层在任务列表之后、空状态之前追加一个习惯 section，显示今日习惯（可勾选打卡）。
- **FR-4**: GroupedTaskSection 的数字徽章从 title Row 移至 ExpansionTile 的 trailing 区域，位于默认 chevron 图标左侧。
- **FR-5**: 当 PomodoroProvider 处于 shortBreak / longBreak 状态时，点击 PomodoroPresetCard 直接跳过休息阶段、启动该预设的新一轮专注。
- **FR-6**: AddTaskBottomSheet 的 name TextField 支持多行输入；通过 Enter 键提交后面板保持打开，仅清空名称和描述输入并重新聚焦名称。
- **FR-7**: SubTaskSection 根据传入的 TaskVisibleRange 过滤子任务（undone 仅未完成、done 仅已完成），并在所有可见范围下都保持"先未完成后已完成"排序。
- **FR-8**: 任务详情页中，当存在 parentTaskId 时，父任务链接从描述上方移至 TaskDetailHeader 内、任务时间显示与任务名之间。

## Non-Functional Requirements
- **NFR-1**: 不引入新的静态分析警告（`flutter analyze` 干净）。
- **NFR-2**: 相关已有测试保持通过；受影响逻辑补充必要单元测试。
- **NFR-3**: 变更范围尽量局部化，不引入跨模块耦合。

## Constraints
- **Technical**: Isar 实体字段不可空性一旦改变需要同步调整所有读写路径。
- **Business**: 个人自用，无需向后兼容策略层，但已存在的 habit 数据不能被破坏。
- **Dependencies**: habit 通知调度需同步感知 remindTime 为空的情况（已有的通知调度逻辑需加 null 判断）。

## Assumptions
- 用户已确认 9 项任务均纳入当前版本目标（`tasks_20261210_143857.md` 即为本次需求清单）。
- "今天"清单展示习惯时复用已有 HabitProvider 和打卡交互，不新增独立数据源。
- 番茄钟休息阶段跳过直接开启新一轮时，应沿用该预设卡对应的预设参数。

## Acceptance Criteria

### AC-1: Drawer 模块间隔
- **Type**: `rule`
- **Given**: 打开 Drawer
- **When**: SmartList、Tags、CustomLists、Filters 全部启用
- **Then**: DrawerHeaderSection 与首个智能清单 tile 之间、智能清单模块底部到下一个模块之间、自定义清单模块底部到过滤器之间，均有可辨别的视觉间隔（Divider 或 padding）。
- **Pass Condition**: 视觉上各分组独立，无拥挤粘连感。
- **Evidence**: 手动检查 Drawer 截图 / 热重载查看。

### AC-2: Habit 允许无提醒时间
- **Type**: `rule`
- **Given**: 创建新习惯表单
- **When**: 用户未选择提醒时间即点击创建
- **Then**: 习惯创建成功，remindTime 字段持久化为 null；列表/详情页对 null 值有合理显示（如不显示时间）。
- **Pass Condition**: Isar 中 habit 的 remindTime 字段为 null；UI 不崩溃。
- **Evidence**: 创建习惯后检查数据库记录与 UI 显示。

### AC-3: "今天"清单显示习惯
- **Type**: `rule`
- **Given**: 当前清单为"今天"且存在至少一个未归档习惯
- **When**: 打开任务主页
- **Then**: 任务列表下方（或上方）显示一个习惯 section，列出今日状态与勾选按钮。
- **Pass Condition**: 习惯在列表中有独立 section，可打卡。
- **Evidence**: 手动浏览；或 widget 测试。

### AC-4: GroupedTaskSection 数字位置
- **Type**: `rule`
- **Given**: 任意非空分组的 TaskListView
- **When**: 查看分组标题行
- **Then**: 数字徽章位于展开/收起 chevron 图标左侧，而非标题文本旁。
- **Pass Condition**: 数字在 trailing 区域，标题文本单独占左侧。
- **Evidence**: 截图 / 热重载查看。

### AC-5: 休息阶段点击预设卡跳过休息
- **Type**: `rule`
- **Given**: 番茄钟处于 shortBreak 或 longBreak 状态
- **When**: 用户点击任意一个 PomodoroPresetCard
- **Then**: 当前休息阶段被取消，立即以该预设卡参数启动新一轮专注。
- **Pass Condition**: provider.status 变为 focus，duration 为该预设的专注时长。
- **Evidence**: 在休息阶段点击预设卡观察状态切换。

### AC-6: AddTaskBottomSheet 多行名称 & 回车原地创建
- **Type**: `rule`
- **Given**: AddTaskBottomSheet 打开
- **When**: 名称输入多行文本后按 Enter
- **Then**: a) 文本可以换行显示；b) 任务被创建；c) 面板保持打开；d) 名称和描述清空，焦点回到名称输入框。
- **Pass Condition**: 以上四点全部满足。
- **Evidence**: 手动交互验证。

### AC-7: SubTaskSection 过滤与排序
- **Type**: `rule`
- **Given**: 一个包含已完成和未完成子任务的主任务
- **When**: visibleRange 为 all / undone / done 三种值
- **Then**: all 时显示全部并先未完成后已完成；undone 时仅显示未完成；done 时仅显示已完成。
- **Pass Condition**: 每种 visibleRange 下子任务列表符合预期。
- **Evidence**: 在任务详情页切换可见范围观察子任务列表。

### AC-8: 主任务链接位置上移
- **Type**: `rule`
- **Given**: 一个存在 parentTaskId 的子任务
- **When**: 打开任务详情页
- **Then**: "父任务: xxx" 链接显示在任务时间区域与任务名称之间，而不是描述上方。
- **Pass Condition**: 父任务链接出现在 TaskDetailHeader 内部，时间下方、名称上方。
- **Evidence**: 手动浏览任务详情页。

### AC-9: 代码质量
- **Type**: `rubric`
- **Dimension**: 变更范围局部性与静态分析
- **Scale**: 1-5
- **Anchors**: 1 = 跨模块大面积改动 + analyze 有新增错误; 3 = 主要改动局限于相关模块，analyze 无新增 error 但有 warning; 5 = 改动仅触及需求相关文件，`flutter analyze` 无新增 warning，相关测试全部通过
- **Pass Threshold**: >= 4
- **Evidence**: `flutter analyze` 输出与 `flutter test` 结果
