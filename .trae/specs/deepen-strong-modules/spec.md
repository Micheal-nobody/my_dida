# 深化四个 Strong 候选模块 Spec

## Why

架构评审识别出四处「浅模块 / 规则重复」：番茄统计在页面与引擎各自实现、任务分组用显示文案当协议、智能清单成员规则写了两遍、习惯创建/编辑表单逐字重复。它们都在近期改动热区，继续演进会反复出现「改一处漏一处」的问题。

## What Changes

- **番茄记录统计深化**：新增 `PomodoroRecordStats` 深模块，用类型化视图对象替代 `Map<String, dynamic>`；预设详情页、统计页、图表、预设卡片只渲染，不再自行过滤/聚合；周起始日、按天分桶、按日期分组收进模块。
- **任务分组身份类型化**：引入有类型的 `TaskGroupKey` 与 `TaskGroup`；分组产出与拖入目标解析共用 key，显示文案只用于 UI；列表、看板、拖拽、测试不再以中文字符串作为协议。
- **智能清单成员规则统一**：新增单一成员判定模块（含日期分桶），watch 流、计数、日期分组复用同一规则；`今天` 包含过期未完成、`明天`/`最近七天` 排除过期等语义保持现状。
- **习惯表单合并**：新增唯一的 `HabitFormDialog`，用可选既有习惯作为种子同时承担创建与编辑；保留正整数校验、进度与完成状态保留、成功提示等现有行为。
- **BREAKING（内部接口）**：`PomodoroHistoryQuery` 的 `Map` 返回、`TaskFilter.groupTasks` 的 `Map<String, List<Task>>`、`TaskListView.groupedTasks`、`moveTaskToGroup(groupTitle:)` 等内部接口将改为类型化形式；不涉及 Isar Schema 与持久化数据。
- 重构完成后**单独输出「无用文件/代码清单」**，不自动删除，等待用户确认。

## Impact

- Affected specs：番茄钟（记录统计）、任务（分组、智能清单、拖拽、计数）、习惯（表单、校验）
- Affected code：
  - `lib/features/pomodoro/{services,pages,widgets,providers}`
  - `lib/core/utils/task_filter.dart`、`lib/features/tasks/{models,services,providers,pages,widgets}`
  - `lib/features/tasks/repositories/task_repository.dart`、`.../task_repository/task_smartTasks_query.dart`
  - `lib/features/habits/{widgets,pages}`
  - 相关测试：`test/unit/task_grouping_test.dart`、`test/pomodoro_provider_test.dart`、`test/habit_dialog_test.dart`、`test/task_page_provider_test.dart`
- 不涉及：Isar 实体与 Schema、数据库迁移、通知投递、路由结构。

## ADDED Requirements

### Requirement: 番茄记录统计模块

系统 SHALL 提供单一的番茄记录统计模块，对外只返回类型化视图对象，封装「只统计已完成记录」「按自然周分桶」「按天聚合分钟数」「按日期倒序分组历史」等规则。

#### Scenario: 预设详情页统计

- **WHEN** 打开某个自定义番茄的预设详情页
- **THEN** 专注天数、今日时长、总时长、本周总量、7 天柱状数据、按周历史记录全部来自统计模块的一次查询结果
- **AND** 页面内不存在 `where(isCompleted)`、`fold(durationMinutes)`、周起始日计算或日期分组代码

#### Scenario: 统计口径一致

- **WHEN** 同一天的数据同时出现在预设卡片、预设详情页与统计页
- **THEN** 「今日专注分钟数」「累计分钟数」「完成数」在各处一致，且只由统计模块计算

#### Scenario: 统计模块可直接测试

- **WHEN** 给定一组内存记录（含未完成记录、跨周记录、同日多条记录）
- **THEN** 可通过统计模块接口断言预设统计、每日分桶、周总量与历史分组，无需 Widget 或数据库

### Requirement: 任务分组的有类型身份

系统 SHALL 以有类型的 `TaskGroupKey` 标识任务分组，分组产出与拖入目标解析使用同一 key；显示文案 SHALL 只由 key 派生，供 UI 展示。

#### Scenario: 分组展示

- **WHEN** 任务列表或看板按日期、优先级、标签、清单或自定义列分组
- **THEN** 每个分组同时带有 key 与展示文案，空分组集合与顺序与现状一致（含固定「已置顶」「未分组」「无标签」）

#### Scenario: 拖拽进入分组

- **WHEN** 把一个任务拖入某个分组
- **THEN** 目标解析依据该分组的 key 而非文案，产生与现状相同的任务变更（置顶、优先级、标签、清单、日期、列归属）

#### Scenario: 文案可独立调整

- **WHEN** 修改任一分组文案（例如「最近7天」改字）
- **THEN** 分组与拖拽语义不变，且测试无需修改

### Requirement: 智能清单成员规则单一来源

系统 SHALL 由同一模块判定任务是否属于某智能清单，并提供统一的日期分桶（已过期 / 更早 / 今天 / 明天 / 最近7天 / 稍后 / 无日期）。

#### Scenario: 列表与计数一致

- **WHEN** 侧栏显示「今天」「明天」「最近7天」「所有」「已完成」「垃圾箱」的数量
- **THEN** 数量与进入对应清单的任务集合使用同一判定规则，逐项一致

#### Scenario: 日期分组复用判定

- **WHEN** 清单按日期分组
- **THEN** 「已过期 / 更早 / 今天 / 明天 / 最近7天 / 稍后 / 无日期」归属来自同一分桶规则，而非另一份实现

#### Scenario: 规则可单元测试

- **WHEN** 给定任务（完成/未完成、有无锚点、昨天/今天/明天/第 7 天）
- **THEN** 可直接断言其智能清单归属与日期分桶，无需 Isar

### Requirement: 统一的习惯表单

系统 SHALL 只提供一个习惯表单模块，通过可选的既有习惯决定创建或编辑，并保持现有行为不变。

#### Scenario: 创建习惯

- **WHEN** 用户在不带种子习惯的情况下打开表单
- **THEN** 初始值为当前时间、每日重复、是/否打卡、单位「次」、目标值 1；确认后创建并提示创建成功

#### Scenario: 编辑习惯

- **WHEN** 用户带既有习惯打开表单
- **THEN** 标题与按钮为编辑/保存，初值来自该习惯；确认后保留 id、开始日期、总打卡次数、最长连续天数，并保留数值打卡进度或是/否完成状态

#### Scenario: 校验行为保持

- **WHEN** 数值打卡的目标值为 0、空值或单位为空
- **THEN** 显示与现状一致的错误文案并阻止提交

## MODIFIED Requirements

### Requirement: 番茄钟历史查询接口

`PomodoroHistoryQuery` SHALL 以类型化结果返回预设统计与周期汇总（记录列表、完成数、总分钟数），不再返回 `Map<String, dynamic>`；调用方不得依赖字符串键。

### Requirement: 任务视图数据

任务列表与看板 SHALL 接收分组对象集合而非 `Map<String, List<Task>>`；自定义列分组与属性分组共用同一分组模型。

## REMOVED Requirements

### Requirement: 无（本 spec 不主动删除文件与公开能力）

**Reason**: 重构产生的冗余文件/代码需先列入清单，经用户确认后才能移入回收站。
**Migration**: 实现完成后输出「无用文件/代码清单」，逐项说明替代位置。
