# Tasks

- [x] Task 1: 删除跨天布局的数据模型与状态字段
  - [x] SubTask 1.1: `task_calendar_view_data.dart` 删除 `CalendarCrossDayTaskLayout` 类，以及 `TaskCalendarViewData` 的 `crossDayLayout` / `crossDayLaneCount` 构造参数与字段
  - [x] SubTask 1.2: `calendar_page_state.dart` 删除 `crossDayLayout` / `crossDayLaneCount` 构造参数与字段

- [x] Task 2: 投影服务与 Provider 停止产出时间段任务与跨天布局
  - [x] SubTask 2.1: `task_calendar_projection_service.dart` 删除 `_buildCrossDayTasks`、`_layoutCrossDayTasks` 及调用处；在组装每日任务时过滤掉 `startTime != null && endTime != null` 的任务（含重复任务实例），再按全天/时间点分组
  - [x] SubTask 2.2: `calendar_page_provider.dart` 删除 `_compactCrossDayLayout`、跨天过滤与合并逻辑，状态输出不再包含跨天字段

- [x] Task 3: 删除周 / 3 天视图的跨天与时间段渲染
  - [x] SubTask 3.1: `calendar_all_day_task_section.dart` 删除 `_renderCrossDayTasks`、`_buildCrossDayTask`，移除跨天 lane 对高度计算与槽位分配的影响
  - [x] SubTask 3.2: `calendar_entry_widgets.dart` 中 `CalendarAllDayTaskEntry` 删除 `isCrossDay` 分支及 `left` / `width` 参数，只保留单日渲染
  - [x] SubTask 3.3: 确认 `calendar_page.dart` 无需修改：月视图任务列表与日期圆点、周 / 3 天视图都消费过滤后的 `state`

- [x] Task 4: 更新测试与文档
  - [x] SubTask 4.1: 更新 `test/task_calendar_projection_service_test.dart`：删除跨天布局断言，新增同日时间段、跨日时间段、重复时间段任务均不进入投影的用例
  - [x] SubTask 4.2: 运行 `flutter analyze` 与相关测试（投影服务、日历 Provider、排期领域测试）
  - [x] SubTask 4.3: 在 `goal.md` 的「直接任务」中纳入本次任务；完成后在 `summary.md` 记录用户可感知变化

- [x] Task 5: 输出无用代码 / 不可达分支清单（按项目规则不擅自删除）
  - [x] SubTask 5.1: 列出删除渲染后变为未使用或不可达的代码，例如 `TaskScheduleDomain.isCrossDay`、全天区拖拽中保留时间段时长的分支，交由用户确认后再处理

# Task Dependencies

- Task 2 依赖 Task 1
- Task 3 依赖 Task 1、Task 2
- Task 4 依赖 Task 1、Task 2、Task 3
- Task 5 依赖 Task 1、Task 2、Task 3
