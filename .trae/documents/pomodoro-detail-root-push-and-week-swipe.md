# 番茄钟预设详情页：根导航推入 + 周滑动切换 实施计划

## Summary

1. 让「预设详情页」和「添加专注记录页」从根 `Navigator` 推入，整页覆盖 go_router `StatefulShellRoute` 的 `BottomNavigationBar`。
2. 将详情页的「本周柱状图」改为可左右滑动切换周：向左滑回到未来（最多停留在当前周）、向右滑回看历史周；按用户确认，**历史记录列表随所选周联动筛选**，头部累计统计（专注天数/今日时长/总时长）保持全部数据不变。

## Current State Analysis

- 详情页入口 [pomodoro_preset_detail_page.dart](file:///e:/code/AndroidApp/my_dida/lib/features/pomodoro/pages/pomodoro_preset_detail_page.dart#L18-L40) 使用 `Navigator.of(context).push`。`/pomodoro` 分支位于 go_router `StatefulShellRoute.indexedStack`（[go_router.dart](file:///e:/code/AndroidApp/my_dida/lib/core/router/go_router.dart#L71-L133)），`Navigator.of(context)` 解析到分支内层 Navigator，页面只占 body 区域，底部导航栏仍可见。
- 添加记录页入口 [pomodoro_add_record_page.dart](file:///e:/code/AndroidApp/my_dida/lib/features/pomodoro/pages/pomodoro_add_record_page.dart#L15-L37) 同样使用 `Navigator.of(context)`。
- 周柱状图 [pomodoro_preset_detail_page.dart](file:///e:/code/AndroidApp/my_dida/lib/features/pomodoro/pages/pomodoro_preset_detail_page.dart#L238-L429) 只按“当前自然周”计算一次：`monday = today - (weekday - 1)`，柱状图、周累计、日期范围、峰值线均为静态。
- 历史记录 [pomodoro_preset_detail_page.dart](file:///e:/code/AndroidApp/my_dida/lib/features/pomodoro/pages/pomodoro_preset_detail_page.dart#L431-L508) 直接按全部 `_records` 分组，未按周过滤。
- `_records` 在 `initState` 一次性加载该预设已完成记录（已按 `startTime` 倒序），切换周无需新增数据库查询。
- go_router 版本 `^17.3.0`，根导航 key 为 `rootNavigatorKey`（[go_router.dart](file:///e:/code/AndroidApp/my_dida/lib/core/router/go_router.dart#L20-L24)）。

## Proposed Changes

### 1. 从根 Navigator 推入（覆盖底部导航栏）

文件：`lib/features/pomodoro/pages/pomodoro_preset_detail_page.dart`

- `PomodoroPresetDetailPage.open` 中改为：
  ```dart
  return Navigator.of(context, rootNavigator: true).push<void>(...);
  ```
  其余 `PageRouteBuilder` 滑入转场、`pageBuilder`、`transitionsBuilder` 保持不变。
- 效果：从「专注」Tab 打开详情页时覆盖整个屏幕（含底部 `BottomNavigationBar`），Android 返回与下滑返回动画不变。

文件：`lib/features/pomodoro/pages/pomodoro_add_record_page.dart`

- `PomodoroAddRecordPage.open` 同步改为 `Navigator.of(context, rootNavigator: true).push<bool>(...)`。详情页已在根 Navigator 上时行为不变，但可保证无论调用方处于哪个 Navigator 都整页覆盖。

不改 `go_router.dart` 路由表，不新增 GoRoute（按用户要求采用根 Navigator 推入）。

### 2. 柱状图与历史记录按周滑动切换

文件：`lib/features/pomodoro/pages/pomodoro_preset_detail_page.dart`

状态新增：

```dart
static const int _maxWeeksBack = 520; // 约 10 年历史周
late final PageController _weekController;
int _weekPage = _maxWeeksBack; // 当前周（最后一页）
```

- `initState` 创建 `_weekController = PageController(initialPage: _maxWeeksBack);`，`dispose` 中释放。
- 新增辅助方法：
  - `DateTime _weekStartForPage(int page)`：以“当前自然周的周一”为基准，`+ Duration(days: 7 * (page - _maxWeeksBack))`。
  - `int get _selectedWeekPage => _weekPage;`（可选）。
  - `ColorScheme` 相关不变。
- 改造 `_buildWeekChartCard`：
  - 卡片容器、周累计时长与日期范围文本保留在 `PageView` 外部，数据取自 `_weekStartForPage(_weekPage)`，在 `onPageChanged` 时 `setState` 刷新。
  - 原静态图表区域改为固定高度（约 160）的横向 `PageView.builder`：
    ```dart
    SizedBox(
      height: 160,
      child: PageView.builder(
        controller: _weekController,
        itemCount: _maxWeeksBack + 1, // 仅过去周 + 当前周，禁止未来周
        onPageChanged: (page) => setState(() => _weekPage = page),
        itemBuilder: (context, page) =>
            _buildWeekChartBody(colorScheme, _weekStartForPage(page)),
      ),
    )
    ```
  - 新增 `_buildWeekChartBody(ColorScheme, DateTime weekStart)`：把现有“纵轴刻度 + 7 根柱 + 峰值红线/标注 + 星期标签”逻辑搬入，按 `weekStart` 对应周（周一至周日）统计 `dayMinutes`；`axisMax`、空柱、峰值线规则保持现状；仅当该页为当前周时高亮“今天”的星期标签。
  - 通过 `PageView` 天然支持左右滑动切换：向右滑 → 上一周，向左滑 → 下一周；当前周为最后一页，继续向左滑会被边界阻挡，无法进入未来周。
- 改造 `_buildHistoryCard`：
  - 计算所选周范围 `weekStart..weekStart + 7 天`，只保留 `startTime` 落在该范围的记录后再按日期倒序分组；分组渲染、日期头 `M月d日`、`HH:mm - HH:mm`、`Nm` 与空状态样式保持不变。
  - 头部累计统计（专注天数/今日时长/总时长）继续使用全部 `_records`，不随周变化。
- 切换周后 `setState` 同时刷新图表与历史记录，实现联动。

### 3. 文档同步

- `docs/version_goal/new_version/summary.md`：把最后一条关于预设详情页的记录补充为“支持左右滑动切换周，柱状图与历史记录按周联动展示”。
- `docs/version_goal/new_version/goal.md`：在对应直接任务条目中补充“可左右滑动切换周查看”。

## Assumptions & Decisions

- 按用户选择：切换周时历史记录一起按周筛选；头部累计统计保持全部数据。
- 按用户选择：禁止滑到当前周之后的未来周；可回看约 10 年历史周（`_maxWeeksBack = 520`）。
- 交互滑动仅作用于图表区域（`PageView`），不整页横向切换，避免与纵向 `ListView` 滚动冲突。
- 统计口径不变：只统计 `isCompleted == true` 的记录；周范围仍按周一至周日。
- 不新增周切换按钮、指示器或“本周”标签；不修改数据层与 go_router 路由表。
- 采用 `Navigator.of(context, rootNavigator: true)` 而非新增 GoRoute：直接符合“从 root 节点 push”的要求，改动最小。

## Verification

1. `flutter analyze`：改动文件无新增 error/warning。
2. `flutter test test/pomodoro_provider_test.dart test/unit/pomodoro_engine_test.dart test/unit/pomodoro_ticker_test.dart test/features/pomodoro/pages/pomodoro_timer_full_screen_page_test.dart`：全部通过（本次改动不涉及数据层，预期不受影响）。
3. 手动验证（`flutter run -t lib/main_dev.dart`）：
   - 专注 Tab 点击预设卡片：详情页从底部滑入并完全覆盖底部导航栏；返回后底部导航栏恢复。
   - 详情页点击「添加记录」：添加记录页同样覆盖底部导航栏，保存后返回详情页并刷新。
   - 图表上向右滑：切到上一周，周累计、日期范围、柱状图、峰值线与历史记录同步变化；向左滑可回到下一周，当前周再向左滑无变化（不发散到未来）。
   - 切到无记录的周：柱状图为空柱，历史区域显示“暂无专注记录”。
