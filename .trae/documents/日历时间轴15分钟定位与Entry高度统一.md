# 日历周/3 天视图：15 分钟刻度定位与 Entry 高度统一

## 摘要

修复 3 天/7 天视图中时间轴 Entry 的渲染位置：不再固定贴在小时块顶部，而是按任务/习惯时间向最近的 15 分钟刻度吸附定位（如 17:36 → 17:30）。同时统一 `calendar_entry_widgets.dart` 中所有 Entry 的高度为 18px；全天区保持现有 28px 槽位节奏与整体高度不变。

## 现状分析

- [virtualized_calendar_time_area.dart](file:///e:/code/AndroidApp/my_dida/lib/features/calendar/widgets/calendar_widgets/virtualized_calendar_time_area.dart) 的 `_buildDateColumn` 以“小时”为单位筛选任务，并把同一小时内的任务按 `top: taskIndex * 20.0` 堆叠在小时块顶部，完全没有使用分钟信息。
- 时间轴一刻钟高度 = `1440 / 24 = 60px`，Entry 高度 18px，因此按分钟算出的位置在一个小时格内可能延伸到下一小时（如 45 分刻度 + 18px），当前“每个小时一个 Stack”的结构会裁剪越界部分。
- `CalendarTimedHabitEntry` 没有固定高度，靠内边距和字号撑开，与 `CalendarTimedTaskEntry` 的 18px 不一致。
- 全天区 `CalendarAllDayTaskSection` 使用 28px 槽位（`_allDayEntryHeight`），`CalendarAllDayTaskEntry` / `CalendarAllDayHabitEntry` 的卡片高度直接等于 28px；全天区整体高度由 `maxCount * 28 + 16` 计算。
- 月视图 `CalendarGridDay` 与本次修改无关。
- 拖拽预览时间 `_calculateTimeFromPosition` 已按 15 分钟吸附，修改后渲染位置与拖拽落点语义一致。

## 方案

### 1. `lib/features/calendar/widgets/calendar_entry_widgets.dart`

- 新增统一高度常量：

```dart
/// 日历中所有 Entry 卡片的统一高度。
const double kCalendarEntryHeight = 18.0;
```

- `CalendarTimedTaskEntry`：删除 `entryHeight` 参数，卡片高度直接使用 `kCalendarEntryHeight`。
- `CalendarTimedHabitEntry`：新增固定高度，与任务 Entry 保持同一视觉规格：
  - 外层 `SizedBox(width: columnWidth, height: kCalendarEntryHeight)`。
  - 内边距/对齐调整为与任务一致：`margin: EdgeInsets.symmetric(horizontal: 2, vertical: 0.5)`、`padding: EdgeInsets.symmetric(horizontal: 4, vertical: 0.5)`、`alignment: Alignment.centerLeft`、`useFittedBox: true`。
- `CalendarAllDayTaskEntry`：
  - 参数 `entryHeight` 重命名为 `slotHeight`（表示槽位步长，仍为 28）。
  - 卡片高度改为 `kCalendarEntryHeight`；在槽位内垂直居中：
    `top = stackIndex * slotHeight + (slotHeight - kCalendarEntryHeight) / 2`。
- `CalendarAllDayHabitEntry`：
  - 参数 `entryHeight` 重命名为 `slotHeight`；可见性判断使用 `stackIndex * slotHeight + slotHeight > availableHeight`。
  - 卡片高度改为 `kCalendarEntryHeight`，同样在槽位内垂直居中。
  - 调整内边距与字号（`fontSize` 10、垂直 padding 0.5、`useFittedBox: true`），保证 18px 高度下文字不溢出。

### 2. `lib/features/calendar/widgets/calendar_widgets/virtualized_calendar_time_area.dart`

- 删除 `_timedEntryHeight`，统一引用 `kCalendarEntryHeight`。
- 将 `_buildDateColumn` 拆分为两层：
  - **网格层**：保留 24 行小时网格与日期列边框，但不再在小时格内渲染 Entry。
  - **Entry 层**：在网格之上叠加一层按日期分列的 `Stack`（高度 = `timeAreaHeight`），Entry 以绝对坐标定位，避免跨小时被裁剪。
- 新增吸附与定位逻辑：

```dart
int _snapMinutes(int minutes) {
  final snapped =
      (minutes / _snapGranularityMinutes).round() * _snapGranularityMinutes;
  return snapped.clamp(0, 24 * 60 - _snapGranularityMinutes);
}
```

- `_buildEntryColumn(date, columnWidth, days)`：
  - 汇总当天 `day.timedTasks` 与 `day.timedHabits`，分别取 `wallAnchor` 的 `hour * 60 + minute` 和 `remindTime.hour * 60 + remindTime.minute`，无时间锚点的任务跳过。
  - 按分钟升序排序后逐个定位：
    - `baseTop = snapped / (24 * 60) * timeAreaHeight`。
    - 同一吸附刻度内的多个 Entry 记录出现序号 `index`，`top = baseTop + index * (_timedEntryHeight + 2)`，首个 Entry 保持刻度位置，后续向下堆叠避免完全重叠。
    - 最终 `top` 限制在 `0 ~ timeAreaHeight - kCalendarEntryHeight`，保证卡片完整可见。
  - 任务使用 `CalendarTimedTaskEntry(task, columnWidth: columnWidth - 4)`，习惯使用 `CalendarTimedHabitEntry(habit, columnWidth: columnWidth - 4)`，均为 `Positioned(left: 2, right: 2)`。
- `build` 中的 `Stack` 增加 Entry 覆盖层（`Positioned.fill` + `Row` + 每个日期一个 `SizedBox(width: dateColumnWidth)`），拖拽预览线与高亮逻辑保持不变。

### 3. `lib/features/calendar/widgets/calendar_all_day_task_section.dart`

- `_allDayEntryHeight` 重命名为 `_allDaySlotHeight`，数值保持 28，`_calculateDynamicHeight` 公式不变。
- 调用 `CalendarAllDayTaskEntry` / `CalendarAllDayHabitEntry` 时传 `slotHeight: _allDaySlotHeight`。
- 结果：所有 Entry 卡片为 18px，全天区仍按 28px 槽位节奏布局，每个槽位上下各留 5px padding，全天区整体高度与现状一致。

### 4. 文档更新（遵循 AGENTS.md）

- 在 `docs/version_goal/new_version/goal.md` 的“直接任务”中加入本任务。
- 完成实现后，在 `docs/version_goal/new_version/summary.md` 增加一条用户可感知的变化说明。

## 假设与决策

- 依据你的答复：“所有 Entry 同高”= 四种 Entry 卡片统一为 18px；“确保全天区高度不变”= 全天区继续使用 28px 槽位步长，18px 卡片在槽位内垂直居中，多出的 10px 作为槽位上下 padding。
- 习惯与任务一样按最近的 15 分钟刻度定位。
- 吸附采用“四舍五入到最近刻度”（17:36 → 17:30，17:38 → 17:45）；23:45 之后的刻度吸附到 23:45，避免卡片被底部裁掉。
- 同一刻度内的多个 Entry 向下堆叠，首个 Entry 保持准确的刻度位置。
- 月视图、全天区高度计算、拖拽改期逻辑均不改变行为。
- 不改动当前工作区中 `calendar_page.dart` 已有的未提交修改。
- 不自动提交 Git；如需提交将使用项目规定的双段式提交信息。

## 验证步骤

1. `flutter analyze` 无新增告警。
2. `flutter test` 通过现有测试（重点 `test/calendar_page_provider_test.dart`、`test/task_calendar_projection_service_test.dart`）。
3. 手动验证：`flutter run -t lib/main_dev.dart`
   - 周视图/3 天视图中创建 17:36 的任务，卡片上边界应位于 17:30。
   - 17:38 的任务应位于 17:45；习惯同样按刻度定位。
   - 同一刻度多个任务时向下堆叠且不消失。
   - 任务与习惯卡片高度一致；全天区卡片高度与时间轴一致，全天区整体高度不变化。
   - 拖拽任务到时间轴仍能按 15 分钟吸附改期；月视图显示不受影响。
