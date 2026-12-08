# Tasks

- [x] Task 1: 数据层支持按预设查询与手动写入记录
  - [x] SubTask 1.1: 在 `lib/features/pomodoro/repositories/pomodoro_record_repository.dart` 新增 `getByPomodoroId(int pomodoroId)`，按 `pomodoroId` 过滤并按 `startTime` 倒序返回。
  - [x] SubTask 1.2: 在 `lib/features/pomodoro/services/pomodoro_engine_interfaces.dart` 的 `PomodoroHistoryQuery` 增加 `getPomodoroRecords(int pomodoroId)` 与 `addRecord(PomodoroRecord record)`。
  - [x] SubTask 1.3: 在 `lib/features/pomodoro/services/pomodoro_engine.dart` 实现上述两个方法（`addRecord` 写入后调用 `_notifyStateChanged()`）。
  - [x] SubTask 1.4: 在 `lib/features/pomodoro/providers/mixin/pomodoro_engine_getter_mixin.dart` 暴露 `getPomodoroRecords` 与 `addRecord`。
  - [x] SubTask 1.5: 在 `test/pomodoro_provider_test.dart` 新增用例：按预设过滤记录、手动写入记录后可在查询与 `getPomodoroTotalStats` 中体现。

- [x] Task 2: 添加专注记录页（图片 2，忽略类型/番茄数/专注笔记）
  - [x] SubTask 2.1: 新增 `lib/features/pomodoro/pages/pomodoro_add_record_page.dart`，实现静态入口 `open(BuildContext, Pomodoro)`，使用 `PageRouteBuilder` 从底部滑入并整页铺满，返回 `Future<bool?>`。
  - [x] SubTask 2.2: 页面 UI 按 spec 实现：AppBar「添加专注记录」、只读「专注任务」、可点击的「开始时间」「结束时间」两行、底部整宽「保存」按钮。
  - [x] SubTask 2.3: 时间行复用 `showDatePicker` 与 `CustomTimePicker` 选择日期时间；默认结束时间为当前时间（截断秒），开始时间为结束时间减 `focusMinutes`。
  - [x] SubTask 2.4: 保存时校验结束时间晚于开始时间且时长 ≥ 1 分钟，非法时 SnackBar 提示且不写入；合法时调用 `provider.addRecord` 构造 `PomodoroRecord(pomodoroId, taskName: 预设名, categoryName: '自定义番茄钟', startTime, endTime, durationMinutes, isCompleted: true)` 并返回 `true`。

- [x] Task 3: 预设详情页（图片 1，忽略周/月/年 Tab）
  - [x] SubTask 3.1: 新增 `lib/features/pomodoro/pages/pomodoro_preset_detail_page.dart`，实现静态入口 `open(BuildContext, Pomodoro)`，转场同 Task 2。
  - [x] SubTask 3.2: 实现头部卡片：笑脸图标、预设名称、`番茄计时 {focusMinutes}m`、三列「专注天数 / 今日时长 / 总时长」、一行「添加记录」「开始专注」按钮；统计数据由该预设已完成记录计算。
  - [x] SubTask 3.3: 「添加记录」调用 `PomodoroAddRecordPage.open`，返回 `true` 后重新加载数据；「开始专注」执行 `setActivePomodoro` + `start()` 并打开 `/pomodoro/timer` 全屏计时页。
  - [x] SubTask 3.4: 实现本周柱状图卡片：本周累计时长、`M月d日 - M月d日` 日期范围、周一至周日柱状图、纵轴 0 到向上取整到 2 小时倍数的最大值、红色峰值参考线与标注、空柱处理。
  - [x] SubTask 3.5: 实现历史记录区：按日期倒序分组，日期头 `M月d日`，每条显示 `HH:mm - HH:mm` 与 `${durationMinutes}m`，无数据显示空状态。
  - [x] SubTask 3.6: 修改 `lib/features/pomodoro/widgets/pomodoro_preset_card.dart` 增加 `onTap` 回调（保留长按删除与播放按钮），并在 `lib/features/pomodoro/pages/pomodoro_page.dart` 中接入打开详情页。

- [x] Task 4: 验证
  - [x] 运行 `flutter analyze`，确认无新增问题。
  - [x] 运行 `flutter test test/pomodoro_provider_test.dart` 与相关测试，确认通过。

- [x] Task 5: 文档同步
  - [x] 在 `docs/version_goal/new_version/goal.md` 的「直接任务」纳入本需求。
  - [x] 在 `docs/version_goal/new_version/summary.md` 记录用户可感知变化（预设详情页、添加记录、滑入转场）。

# Task Dependencies

- Task 2 与 Task 3 依赖 Task 1 完成（需要 `getPomodoroRecords` 与 `addRecord`）。
- Task 2 与 Task 3 之间仅通过 `PomodoroAddRecordPage.open` 契约关联，可在契约确定后并行实现，但不得同时修改同一文件。
- Task 4 依赖 Task 1、Task 2、Task 3 全部完成。
- Task 5 依赖 Task 4 完成。
