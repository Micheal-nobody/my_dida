# 移除日历中时间段任务渲染 Spec

## Why

日历页目前会展示 `startTime != null && endTime != null` 的时间段任务：月视图的任务列表与日期圆点、周/3 天视图的时间轴条目与全天区跨天条形都会出现它们。这类任务不符合当前以「时间点 + 全天」为主的使用方式，且跨天条形与布局计算增加了维护成本。本次将其从日历页所有视图中彻底移除。

## What Changes

- 月视图：日期圆点与底部任务列表不再包含时间段任务。
- 周 / 3 天视图：时间轴不再出现时间段任务；全天区不再出现跨天条形，也不再为跨天任务预留高度。
- 投影服务（`TaskCalendarProjectionService`）在组装每日任务时过滤掉所有时间段任务，包含重复任务的实例投影；不再计算跨天任务与跨天布局。
- 删除跨天布局数据链路：`CalendarCrossDayTaskLayout`、`TaskCalendarViewData.crossDayLayout` / `crossDayLaneCount`、`CalendarPageState` 对应字段，以及 `CalendarPageProvider` 中的跨天合并与 lane 压缩逻辑。
- `CalendarAllDayTaskEntry` 删除跨天渲染分支及仅为跨天服务的 `isCrossDay`、`left`、`width` 参数。
- **BREAKING**（仅内部 API）：`TaskCalendarViewData` 与 `CalendarPageState` 的跨天相关构造参数被移除。
- 更新受影响的投影服务测试，并同步 `goal.md` / `summary.md`。

说明：`calendar_page.dart` 本身不直接区分时间段任务，月/周/3 天视图的条目都来自 `CalendarPageProvider.state`。因此在数据组装层过滤并删除跨天渲染代码即可覆盖「所有视图」，页面文件预计无需改动。

## Impact

- Affected specs: 日历展示、日历任务投影
- Affected code:
  - `lib/features/calendar/services/task_calendar_projection_service.dart`
  - `lib/features/calendar/models/task_calendar_view_data.dart`
  - `lib/features/calendar/models/calendar_page_state.dart`
  - `lib/features/calendar/providers/calendar_page_provider.dart`
  - `lib/features/calendar/widgets/calendar_all_day_task_section.dart`
  - `lib/features/calendar/widgets/calendar_entry_widgets.dart`
  - `test/task_calendar_projection_service_test.dart`
  - `docs/version_goal/new_version/goal.md`、`docs/version_goal/new_version/summary.md`

## ADDED Requirements

### Requirement: 时间段任务不参与日历展示

系统 SHALL 在日历页的月视图、周视图与 3 天视图中排除所有 `startTime` 与 `endTime` 均不为空的任务，不渲染任何条目、圆点或高度占位。

#### Scenario: 月视图

- **WHEN** 用户在某日期查看月视图，该日期存在时间段任务
- **THEN** 日期圆点与底部任务列表均不包含该任务

#### Scenario: 周 / 3 天视图

- **WHEN** 用户查看周视图或 3 天视图，可见日期内存在时间段任务
- **THEN** 时间轴与全天区均不渲染该任务，全天区高度也不为其预留

#### Scenario: 重复时间段任务

- **WHEN** 重复任务的时间段实例落在可见日期内
- **THEN** 不生成任何日历条目，也不占用分页额度

#### Scenario: 时间点与全天单点任务

- **WHEN** 任务仅有开始时间，或为仅有开始日期的全天任务
- **THEN** 仍按现有逻辑正常展示、拖拽与排序

## MODIFIED Requirements

无。

## REMOVED Requirements

### Requirement: 跨天时间段条形展示

**Reason**: 时间段任务不再在日历页渲染，跨天布局数据与条形渲染失去使用场景。

**Migration**: 无需数据迁移。任务的时间段数据保持不变，仍可在任务详情页查看与编辑；仅日历页不再展示。
