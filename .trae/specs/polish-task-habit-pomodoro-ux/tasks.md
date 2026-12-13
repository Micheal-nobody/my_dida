# Tasks

- [x] Task 1: 统一任务卡片滑动配色
  - [x] SubTask 1.1: 将 [dismissible_task_wrapper.dart](file:///e:/code/AndroidApp/my_dida/lib/features/tasks/widgets/task/dismissible_task_wrapper.dart) 左滑背景改为 `Colors.blue`、右滑背景改为 `Colors.red`，图标统一为白色；垃圾桶清单左滑仍显示还原图标。
  - [x] SubTask 1.2: 确认列表、看板、垃圾桶等所有使用该 wrapper 的场景滑动色一致。

- [x] Task 2: 任务列表分页加载
  - [x] SubTask 2.1: 新增按全局顺序分批放行的分页逻辑（默认每页 20 条），把「已排序分组」的完整结果切成当前页可见的任务集合，保证分组内顺序不变。
  - [x] SubTask 2.2: 将 [task_list_view.dart](file:///e:/code/AndroidApp/my_dida/lib/features/tasks/widgets/task/task_list_view.dart) 改为有状态视图，维护当前页数量与滚动控制器，滚动到末尾附近自动加载下一页，并在分组末尾提供「加载更多（剩余 N）」入口。
  - [x] SubTask 2.3: 切换清单、排序、分组、可见范围时重置分页；以清单与视图状态作为分页作用域 key。
  - [x] SubTask 2.4: 多选模式下取消分页限制，保证所有任务可见可选，批量操作结果与现有行为一致。
  - [x] SubTask 2.5: 看板视图维持现有按需构建逻辑，不受分页影响。

- [x] Task 3: 修复番茄钟重复与提前提醒
  - [x] SubTask 3.1: 在 [pomodoro_session.dart](file:///e:/code/AndroidApp/my_dida/lib/features/pomodoro/services/pomodoro_session.dart) 中修复 `_isCatchingUp` 异步竞态：事件处理入口同步快照补时标志，后台补时完成不再额外主动提醒。
  - [x] SubTask 3.2: 改为单通道投递：前台运行不注册定时通知，阶段完成时即时提醒一次；应用进入后台时按剩余时长注册定时通知，回到前台时取消定时通知并按墙钟补时。
  - [x] SubTask 3.3: 将通知的取消与重新调度串行化（先 await 取消再调度），避免新通知被旧取消清掉。
  - [x] SubTask 3.4: 修正 `_performTick` 的秒级截断累计漂移，保留亚秒余量，使界面倒计时归零时刻与通知触发时刻一致。
  - [x] SubTask 3.5: 补充/更新番茄钟测试，覆盖前台完成只提醒一次、后台完成不重复提醒、暂停恢复重新注册通知、补时完成不提醒。

- [x] Task 4: 补齐习惯跳过入口与状态反馈
  - [x] SubTask 4.1: [habit_card.dart](file:///e:/code/AndroidApp/my_dida/lib/features/habits/widgets/habit_card.dart) 在 `isTodaySkipped` 时显示「已跳过今天」文案，保留置灰表现与禁用打卡点击。
  - [x] SubTask 4.2: 为习惯卡片增加显式的「跳过今天」入口（长按菜单或更多操作），复用 [habits_page.dart](file:///e:/code/AndroidApp/my_dida/lib/features/habits/pages/habits_page.dart) 已有的确认对话框与 `skipToday`。
  - [x] SubTask 4.3: 任务页「今天」清单的 `TodayHabitSection` 不再过滤掉已跳过的习惯，改为置灰展示并标注已跳过。
  - [x] SubTask 4.4: 确认跳过仍不影响日/周/月统计与次日重置逻辑。

- [x] Task 5: 子任务时间与循环标记
  - [x] SubTask 5.1: 在 [sub_task_section.dart](file:///e:/code/AndroidApp/my_dida/lib/features/tasks/widgets/task_detail/widgets/sub_task_section.dart) 为每个子任务增加时间行，复用 `TaskScheduleDomain.wallAnchor` 与 `TimeFormatter.formatTaskDate`，与任务卡片格式一致。
  - [x] SubTask 5.2: 子任务 `rrule` 非空时在时间行追加主题色 `Icons.repeat_rounded` 图标；无时间也无循环时不渲染空占位。
  - [x] SubTask 5.3: 保持已完成子任务的置灰与现有排序逻辑不变。

- [x] Task 6: 同步版本目标与摘要
  - [x] SubTask 6.1: 在 `docs/version_goal/new_version/goal.md` 的「直接任务」中登记本次 5 项变化。
  - [x] SubTask 6.2: 实现完成后在 `docs/version_goal/new_version/summary.md` 记录用户可感知变化，不写实现细节。

- [x] Task 7: 静态检查与测试
  - [x] SubTask 7.1: 运行 `flutter analyze`，无错误。
  - [x] SubTask 7.2: 运行 `flutter test`，全部通过（重点覆盖 `test/task_page_provider_test.dart`、`test/unit/pomodoro_engine_test.dart`、`test/services/habit_lifecycle_manager_test.dart`、`test/task_detail_page_initialization_test.dart`）。

# Task Dependencies

- Task 3 的 SubTask 3.2 依赖 SubTask 3.1（先修复竞态，再调整投递通道）
- Task 3 的 SubTask 3.5 依赖 SubTask 3.1–3.4
- Task 6 的 SubTask 6.2 依赖 Task 1–5 全部完成
- Task 7 依赖 Task 1–6 全部完成
- Task 1、Task 2、Task 4、Task 5 之间互相独立，可并行
