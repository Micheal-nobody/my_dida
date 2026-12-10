# my_dida - Drawer & 快捷任务体验优化 - Implementation Plan

## Task 1: Drawer 模块间隔补齐
- **Status**: `pending`
- **Priority**: medium
- **Depends On**: None
- **Description**:
  - `DrawerBodySection` 中 SmartListSubSection 之后补 `_buildDivider()`；CustomListSubSection 之后已有 divider，保留确认。重点是智能清单模块底部到下一个模块之间的分隔。
  - TodoDrawer 中 DrawerHeaderSection 与 DrawerBodySection 之间的 SizedBox(height: paddingS) 确认存在，无需额外改动。
  - 涉及文件：`lib/features/tasks/widgets/task/drawer/drawer_body_section.dart`
- **Acceptance Criteria Addressed**: AC-1
- **Test Requirements**:
  - `rule` TR-1.1: 打开 Drawer，SmartList 和 CustomList 都启用时，两者之间有 divider 或等价视觉间隔；手动观察截图。
  - `rule` TR-1.2: `flutter analyze` 无新增 warning。
- **Notes**: 改动极小，仅补一个 `_buildDivider()` 调用。

## Task 2: Habit remindTime 可空 & 创建默认空
- **Status**: `pending`
- **Priority**: high
- **Depends On**: None
- **Description**:
  - 将 `Habit.remindTime` 从 `DateTime` 改为 `DateTime?`，同步更新：
    - `Habit` 构造函数：remindTime 改为 required nullable 或可选
    - `Habit.fromJson`：remindTime 无值时返回 null 而非 DateTime.now()
    - `Habit.toJson`：remindTime 为 null 时不序列化或存 null
    - 引用 remindTime 的 UI 和通知调度逻辑全部加 null 判断
  - `HabitFormDialog`：
    - 新建习惯时 `_selectedTime` 改为 `TimeOfDay?`，初始为 null（而不是当前时间）
    - UI 显示"未设置提醒"，点击选择器后才显示时间
    - 创建/编辑时 remindTime 为 null 则保存 null
  - 涉及文件：`lib/features/habits/models/habit.dart`、`lib/features/habits/widgets/habit_form_dialog.dart`、引用 remindTime 的通知/提醒逻辑（待搜索确认）
- **Acceptance Criteria Addressed**: AC-2
- **Test Requirements**:
  - `rule` TR-2.1: 创建习惯未选提醒时间 → Isar 中 remindTime 字段为 null；UI 正常显示
  - `rule` TR-2.2: 编辑已有 remindTime 的习惯 → 保留原值；编辑时清空 → 存 null
  - `rule` TR-2.3: 已有提醒时间的习惯打开编辑表单 → 正确显示原时间
  - `rule` TR-2.4: `flutter analyze` 无新增 warning
- **Notes**: 搜索调用 `habit.remindTime` 的全部位置，逐个加 null safety。

## Task 3: "今天"清单显示今日习惯 section
- **Status**: `pending`
- **Priority**: high
- **Depends On**: None
- **Description**:
  - `TaskPage` 已 Consumer3 引入 HabitProvider；在 `TaskListView` 或 `TaskPage.body` 中，当 `isTodayTasks == true` 时，在任务 sections 之后追加一个"HabitSection"
  - HabitSection 展示今日习惯（未归档 + 今日未跳过），提供打卡交互
  - 涉及文件：`lib/features/tasks/widgets/task/task_list_view.dart`（或新建一个 habit section widget）、`lib/features/tasks/pages/task_page.dart`
- **Acceptance Criteria Addressed**: AC-3
- **Test Requirements**:
  - `rule` TR-3.1: 当前清单为"今天"且有习惯时 → 列表底部出现习惯 section
  - `rule` TR-3.2: 当前清单非"今天"时 → 习惯 section 不出现
  - `rule` TR-3.3: 习惯 section 内打卡/取消打卡 → 状态正确更新
  - `rule` TR-3.4: `flutter analyze` 无新增 warning
- **Notes**: 优先复用已有 `HabitProvider` 和打卡交互 widget，避免重写。

## Task 4: GroupedTaskSection 数字移至 chevron 左侧
- **Status**: `pending`
- **Priority**: medium
- **Depends On**: None
- **Description**:
  - 将 ExpansionTile title Row 中的数字 Container 移出 title，改为放到 ExpansionTile 的 trailing。ExpansionTile 自带 chevron，自定义 trailing 后 chevron 会消失，需要手动加上 chevron + 数字。
  - 或更简单：保留默认 ExpansionTile chevron，使用 `trailing` 属性放数字；但 ExpansionTile 默认 trailing 有 chevron，自定义 trailing 会替换它 → 需要用 ExpansionTileTheme 或自定义 trailing 包含 [数字, chevron]。
  - 涉及文件：`lib/features/tasks/widgets/task_detail/widgets/grouped_task_section.dart`
- **Acceptance Criteria Addressed**: AC-4
- **Test Requirements**:
  - `rule` TR-4.1: 展开/收起状态下，数字徽章都在 chevron 左侧
  - `rule` TR-4.2: `flutter analyze` 无新增 warning
- **Notes**: 改动需注意 ExpansionTile trailing 替换默认 chevron 的行为。

## Task 5: 休息阶段点击预设卡跳过休息
- **Status**: `pending`
- **Priority**: high
- **Depends On**: None
- **Description**:
  - `PomodoroPage` 中 `PomodoroPresetCard.onTap` 增加逻辑：检查 `provider.status` 若为 `shortBreak` 或 `longBreak`，则跳过休息直接用该预设启动新专注；否则维持原有打开详情页行为。
  - 需要在 PomodoroProvider 上确认跳过休息 + 开启新预设的 API（可能需要新增方法或组合调用现有 start/skip 方法）。
  - 涉及文件：`lib/features/pomodoro/pages/pomodoro_page.dart`、`lib/features/pomodoro/providers/pomodoro_provider.dart`
- **Acceptance Criteria Addressed**: AC-5
- **Test Requirements**:
  - `rule` TR-5.1: 短休/长休中点击预设卡 → provider.status 立即变为 focus，使用点击的预设卡参数
  - `rule` TR-5.2: idle/focus 中点击预设卡 → 行为不变（打开详情页）
  - `rule` TR-5.3: `flutter analyze` 无新增 warning
- **Notes**: 需先确认 PomodoroProvider 现有 API 是否能直接跳过；否则需新增 skipBreakAndStart(presetId)。

## Task 6: AddTaskBottomSheet name 支持多行 & Enter 原地创建
- **Status**: `pending`
- **Priority**: medium
- **Depends On**: None
- **Description**:
  - name TextField 添加 `maxLines: null` 使其可换行；同时可能需要调整 `minLines: 1`
  - Enter 原地创建逻辑已通过 `onSubmitted: _addTaskAndContinue()` 实现，确认行为正确即可，无需改动
  - 涉及文件：`lib/features/tasks/widgets/task_detail/widgets/add_task_bottom_sheet.dart`
- **Acceptance Criteria Addressed**: AC-6
- **Test Requirements**:
  - `rule` TR-6.1: name 输入超过一行时自动换行显示
  - `rule` TR-6.2: Enter 键提交后面板保留、输入清空、焦点回到 name
  - `rule` TR-6.3: Send 按钮提交后面板关闭（行为不变）
  - `rule` TR-6.4: `flutter analyze` 无新增 warning
- **Notes**: Enter 原地创建已实现，只需验证；主要改动是 TextField maxLines。

## Task 7: SubTaskSection 按 visibleRange 过滤并统一排序
- **Status**: `pending`
- **Priority**: medium
- **Depends On**: None
- **Description**:
  - `SubTaskSection._orderedSubTasks` 改为：先按 visibleRange 过滤（undone → where !isDone; done → where isDone; all → 不过滤），再统一排序为"先未完成后已完成"。
  - 涉及文件：`lib/features/tasks/widgets/task_detail/widgets/sub_task_section.dart`
- **Acceptance Criteria Addressed**: AC-7
- **Test Requirements**:
  - `rule` TR-7.1: visibleRange=undone → 仅显示未完成子任务
  - `rule` TR-7.2: visibleRange=done → 仅显示已完成子任务
  - `rule` TR-7.3: visibleRange=all → 显示全部且未完成在前
  - `rule` TR-7.4: `flutter analyze` 无新增 warning
- **Notes**: 当前只在 all 时排序，其他范围直接返回未排序列表。

## Task 8: 父任务链接移至 TaskDetailHeader 内时间与名称之间
- **Status**: `pending`
- **Priority**: low
- **Depends On**: None
- **Description**:
  - 从 `task_detail_page.dart` 的 ScrollView children 中移除 parentTask 相关的 FutureBuilder Row。
  - 将父任务链接逻辑上移到 `TaskDetailHeader` 内部，插入到时间区域与任务名 Text 之间。
  - 需要读取 TaskDetailHeader 的当前结构确认插入位置。
  - 涉及文件：`lib/features/tasks/pages/task_detail_page.dart`、`lib/features/tasks/widgets/task_detail/widgets/task_detail_header.dart`
- **Acceptance Criteria Addressed**: AC-8
- **Test Requirements**:
  - `rule` TR-8.1: 存在 parentTaskId 时，"父任务: xxx" 显示在 TaskDetailHeader 内、时间下方、任务名上方
  - `rule` TR-8.2: 不存在 parentTaskId 时，TaskDetailHeader 显示不变
  - `rule` TR-8.3: `flutter analyze` 无新增 warning
- **Notes**: 可能需要把 TaskProvider 的查询也传入 TaskDetailHeader。

## Task 9: 全量代码质量验证
- **Status**: `pending`
- **Priority**: high
- **Depends On**: Task 1, Task 2, Task 3, Task 4, Task 5, Task 6, Task 7, Task 8
- **Description**:
  - 所有实现完成后，运行 `flutter analyze` 和 `flutter test`，修复 warning / test failure
  - 更新 `docs/version_goal/new_version/summary.md` 记录本次用户可感知的变更
- **Acceptance Criteria Addressed**: AC-9
- **Test Requirements**:
  - `rule` TR-9.1: `flutter analyze` 无新增 warning / error
  - `rule` TR-9.2: `flutter test` 全部通过
  - `rubric` TR-9.3: 变更范围局部性；scale 1-5；anchors 1=跨模块大面积改动+analyze 新增错误 / 3=局部改动但有 warning / 5=仅触及需求文件且 analyze 无 warning 测试全过；threshold >= 4
- **Notes**: 最终验证关卡。
