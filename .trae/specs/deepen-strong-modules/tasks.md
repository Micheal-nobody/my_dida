# Tasks

- [x] Task 1: 深化番茄记录统计模块
  - [x] SubTask 1.1: 在 `lib/features/pomodoro/services/` 定义类型化结果对象：预设统计（专注天数、今日分钟、累计分钟、完成数）、周统计（周总量、7 天分钟数组）、周历史分组（日期 + 记录列表）、周期汇总（记录、完成数、总分钟）
  - [x] SubTask 1.2: 实现 `PomodoroRecordStats`，接收 `PomodoroRecordRepository`，封装只取已完成、自然周（周一）起始日、按天分桶、按日期倒序分组、分钟格式化所需数据
  - [x] SubTask 1.3: `PomodoroEngineImpl` 的 `PomodoroHistoryQuery` 统计方法改为委托统计模块并返回类型化结果；同步更新 `pomodoro_engine_interfaces.dart` 与 `pomodoro_engine_getter_mixin.dart`
  - [x] SubTask 1.4: 改造 `pomodoro_preset_detail_page.dart`、`pomodoro_summary_page.dart`、`pomodoro_preset_card.dart`、`pomodoro_preset_stats_section.dart`、`pomodoro_charts.dart`，删除页面内自算统计与周起始日计算
  - [x] SubTask 1.5: 新增 `test/unit/pomodoro_record_stats_test.dart`（未完成记录、跨周、同日多条、空数据）；更新 `test/pomodoro_provider_test.dart` 中的 Map 断言语义
  - [x] SubTask 1.6: 运行 `flutter analyze` 与 `flutter test test/unit/pomodoro_record_stats_test.dart test/pomodoro_provider_test.dart`

- [x] Task 2: 给任务分组一个有类型的身份
  - [x] SubTask 2.1: 定义 `TaskGroupKey`（覆盖已置顶、优先级、标签/无标签、清单、日期桶、未分组、自定义列）与 `TaskGroup`（key、任务列表、由 key 派生的展示文案）
  - [x] SubTask 2.2: 将 `TaskFilter.groupTasks` 改为返回有序的 `List<TaskGroup>`，包含固定空分组；`getPhysicalTaskGroups` 复用同一模型
  - [x] SubTask 2.3: `TaskGroupingService.resolveTarget` 改为接收 `TaskGroupKey`；`TaskPageProvider.moveTaskToGroup` 同步改签名
  - [x] SubTask 2.4: 改造 `task_page.dart`、`task_list_view.dart`、`task_kanban_view.dart`、`task_column_group.dart` 的消费方式，UI 只读取分组对象
  - [x] SubTask 2.5: 更新 `test/unit/task_grouping_test.dart` 为断言 key；新增「修改展示文案不影响分组归属与拖拽目标」用例
  - [x] SubTask 2.6: 运行 `flutter analyze` 与 `flutter test test/unit/task_grouping_test.dart test/task_page_provider_test.dart`

- [x] Task 3: 统一智能清单成员规则
  - [x] SubTask 3.1: 新增纯函数模块，提供「任务是否属于某智能清单」判定与「日期分桶」（已过期/更早/今天/明天/最近7天/稍后/无日期）
  - [x] SubTask 3.2: `watchTodayTasks` / `watchTomorrowTasks` / `watchNext7DaysTasks` 改为基于该判定过滤
  - [x] SubTask 3.3: `getTodayTasksCount` / `getTomorrowTasksCount` / `getNext7DaysTasksCount` 等计数改为复用判定（`deletedAt`、`isDone` 可保留 Isar 快路径）
  - [x] SubTask 3.4: `task_filter.dart` 的日期分组改用统一分桶，删除重复的日期比较代码
  - [x] SubTask 3.5: 新增 `test/unit/smart_list_membership_test.dart`：今天包含过期未完成、明天/最近7天排除过期、最近7天边界（第 6 天命中、第 7 天不命中）、无锚点不计入
  - [x] SubTask 3.6: 运行 `flutter analyze` 与 `flutter test test/unit/smart_list_membership_test.dart test/unit/task_grouping_test.dart test/task_page_provider_test.dart`

- [x] Task 4: 合并习惯创建与编辑表单
  - [x] SubTask 4.1: 新建唯一的习惯表单模块（`Habit?` 种子决定标题/按钮/初值/提交语义），迁移现有字段、图标选择、类型切换重置、提醒与重复选择、正整数与单位校验、成功提示
  - [x] SubTask 4.2: 替换 `habits_page.dart` 与 `habit_manage_page.dart` 中的创建/编辑入口
  - [x] SubTask 4.3: 更新 `test/habit_dialog_test.dart`，通过同一表单覆盖创建校验、编辑保留是/否完成状态、切换数值打卡安全重置三个场景
  - [x] SubTask 4.4: 运行 `flutter analyze` 与 `flutter test test/habit_dialog_test.dart`

- [x] Task 5: 文档与收尾
  - [x] SubTask 5.1: 将本次内部重构纳入 `docs/version_goal/new_version/goal.md` 的「直接任务」；若出现用户可感知变化再更新 `summary.md`，预计不更新
  - [x] SubTask 5.2: 输出「无用文件/代码清单」（如旧的 Add/Edit 习惯对话框、旧分组 Map 接口、旧统计 Map 键），逐项给出替代位置，**不执行删除**
  - [x] SubTask 5.3: 运行全量 `flutter analyze` 与 `flutter test`，确认无新增失败（全量 290 个用例中 289 通过；唯一失败 `test/unit/task_card_style_test.dart` 为未改动文件上的既有 1px 布局断言，HEAD 即存在，与本次无关）

# Task Dependencies

- Task 1、Task 2、Task 3、Task 4 相互独立，可并行
- Task 2 与 Task 3 共享 `task_filter.dart`：先完成 Task 3.1 的日期分桶，再落地 Task 2.2 的分组产出，避免同一文件反复改写
- Task 5 依赖 Task 1-4 全部完成
