# Tasks

- [x] Task 1: 主题基础设施与接线
  - [x] SubTask 1.1: 在 `lib/core/themes/app_theme.dart` 抽取浅色/深色公共构造，新增 `AppTheme.dark(AppColorPalette)`，按 spec 的深色取值配置 `ColorScheme`、`scaffoldBackgroundColor`、`AppBarTheme`（浅色 primary 顶栏、深色 surfaceContainer 顶栏）、`CardTheme`（`surfaceContainerLowest`、elevation 0）、`dividerTheme`、`checkboxTheme`、`disabledColor`。
  - [x] SubTask 1.2: 在 `lib/core/themes/extensions/app_semantic_colors.dart` 新增 `AppSemanticColors.dark()` 并挂到深色主题 `extensions`。
  - [x] SubTask 1.3: 修改 `lib/main.dart`：`MaterialApp.router` 增加 `darkTheme: AppTheme.dark(themeController.palette)`，`themeMode` 改为监听 `SidebarConfigProvider` 的 `config.theme` 映射（system/light/dark）。
  - [x] SubTask 1.4: 精简 `lib/core/themes/app_theme_controller.dart`，只保留 `palette` 职责，移除不再使用的 `themeMode` 状态与 `setThemeMode`，并同步 `main.dart` 中的构造调用。

- [x] Task 2: 设置模块深色适配
  - [x] 替换 `pages/settings_page.dart`、`pages/sidebar_settings_page.dart`、`pages/smart_lists_settings_page.dart` 中 `Colors.white` 卡片、`Colors.grey.shade*` 头像/说明文字，改用 `surfaceContainerLowest` / `surfaceContainerHighest` / `onSurfaceVariant`。
  - [x] 替换 `widgets/data_management_settings_section.dart`、`widgets/data_management_dialogs.dart` 的白色卡片与 `Colors.red`/`Colors.white`，改用 `surfaceContainerLowest`、`colorScheme.error`、`colorScheme.onError`。
  - [x] 替换 `widgets/settings_preference_dialogs.dart`、`widgets/sort_and_group_dialog.dart`、`widgets/visible_range_dialog.dart` 的 `Colors.black87`/`Colors.grey`，改用 `onSurface`/`onSurfaceVariant`（后两者经检查无需改动）。
  - [x] 验证：设置页“主题”切换后，本页所有卡片、弹窗、分割线在深色下无白底或黑字残留。

- [x] Task 3: 任务模块深色适配
  - [x] 移除 `pages/task_page.dart`、`pages/search_page.dart`、`pages/four_quadrants_page.dart`、`pages/task_detail_page.dart` 中 AppBar 的 `backgroundColor: colorScheme.primary` 覆盖（改由 AppBarTheme 提供）；`four_quadrants_page.dart` 的白色卡片、`black87`、`grey[300]/grey[400]` 改主题色；`search_page.dart` 的 `grey.shade100` 输入底色改 `surfaceContainer`。
  - [x] 清理 `widgets/task/task_card.dart`、`widgets/task/drawer/drawer_header_section.dart`、`widgets/task/drawer/drawer_search_section.dart`、`widgets/task/task_kanban_view.dart`、`widgets/task/task_batch_action_bar.dart` 中的灰色文字/头像底色/输入框底色。
  - [x] 清理 `widgets/task_detail/dialogs/associate_main_task_dialog.dart`、`tag_picker_dialog.dart`、`task_remind_dialog.dart`、`widgets/task_detail/widgets/grouped_task_section.dart`、`add_task_bottom_sheet.dart`、`widgets/add_task/*`、`widgets/search/search_filter_chips.dart`、`widgets/selectors/*` 中的 `Colors.black87`/`Colors.black`/`Colors.grey*`，改用 `onSurface`/`onSurfaceVariant`/`outlineVariant`/`surfaceContainer*`。
  - [x] 验证：任务列表、看板、多选栏、侧边栏、任务详情、搜索页在深色下文字与背景对比正常。

- [x] Task 4: 日历模块深色适配
  - [x] 移除 `pages/calendar_page.dart` 中 AppBar 的 `backgroundColor: colorScheme.primary` 覆盖。
  - [x] 检查并清理 `widgets/calendar_widgets/`（`calendar_date_header.dart`、`calendar_entry_card.dart`、`virtualized_calendar_time_area.dart`、`calendar_scrollable_content.dart`、`calendar_task_list_bottom.dart`）、`calendar_all_day_task_section.dart`、`calendar_entry_widgets.dart`、`calendar_visible_range_dialog.dart` 中依赖浅色的背景/文字/分割线；`calendar_entry_card.dart` 饱和度色块上的白色文字保留。
  - [x] 验证：日历月/周/3 天视图在深色下网格、时间轴、日期头、任务条目均清晰可读。

- [x] Task 5: 习惯模块深色适配
  - [x] 清理 `pages/habits_page.dart`、`pages/habit_manage_page.dart`、`pages/habit_archived_page.dart`、`pages/habit_data_summary_page.dart` 的页面背景与文字取色。
  - [x] 清理 `widgets/habit_card.dart`、`add_habit_dialog.dart`、`edit_habit_dialog.dart`、`habit_check_in_dialog.dart`、`habit_visible_range_dialog.dart` 中的 `Colors.grey*` 底/文字、`Colors.green[50]`/`green[200]` 面板，改用 `surfaceContainer*`、`onSurfaceVariant`、`semanticColors.success`（带透明度）等；按钮/图标上的白色对比色保留。
  - [x] 改造 `widgets/habit_day_summary_section.dart`、`habit_week_summary_section.dart`、`habit_month_summary_section.dart`、`habit_summary_painters.dart`：说明文字改 `onSurfaceVariant`，绿色/蓝色状态改 `semanticColors.success`/`colorScheme.primary`，绘制器从构造参数接收网格色、文字色、空白格色（由调用方从 `Theme.of(context)` 传入），不再内部写死 `Colors.grey.shade100` 与 `Colors.grey`。
  - [x] 验证：习惯列表、打卡弹窗、日/周/月统计与热力图在深色下均可读。

- [x] Task 6: 番茄钟模块深色适配
  - [x] 清理 `pages/pomodoro_page.dart`、`pages/pomodoro_summary_page.dart`、`widgets/pomodoro_metric_card.dart`、`pomodoro_preset_card.dart`、`pomodoro_mini_control_bar.dart`、`pomodoro_record_tile.dart`、`pomodoro_preset_stats_section.dart`、`associate_task_dialog.dart`、`timer_controls.dart` 中残留的白色卡片、`grey.shade200`、`Colors.blue`、`Colors.red`、`Colors.white` 前景色，改用主题色（危险操作用 `error`，主操作用 `primary`/`onPrimary`）。
  - [x] 重写 `widgets/pomodoro_charts.dart` 的颜色来源：卡片背景 `surfaceContainerLowest`、标题 `onSurface`、刻度/图例 `onSurfaceVariant`、网格/空白柱 `surfaceContainerHighest`、阴影按 brightness 调整；给自定义 painter（环形图、折线/散点等）传入背景色与文字色参数，移除内部 `Colors.white`/`Colors.black87`。
  - [x] 调整 `pages/pomodoro_timer_full_screen_page.dart`：白底模式背景使用 `colorScheme.surface`，禁用/按钮底色使用主题容器色；沉浸模式保持黑底白字；`widgets/flip_clock.dart` 的投影黑色保留。
  - [x] 验证：番茄钟主页、全屏计时、汇总图表、记录列表在深色下可读。

- [x] Task 7: 共享组件深色适配
  - [x] 清理 `lib/shared/widgets/common_widgets.dart` 的图标选择器 `Colors.blue`/`Colors.grey[*]`/`Colors.white`，改用 `primary`/`onPrimary`/`surfaceContainerHighest`/`onSurfaceVariant`。
  - [x] 清理 `lib/shared/widgets/base_bottom_sheet_layout.dart` 的灰色取消文字与 `foregroundColor: Colors.white`（改 `onSurfaceVariant`、`onPrimary`）。
  - [x] 检查 `lib/shared/widgets/dialog_utils.dart`、`base_form_dialog.dart`、`inline_editable_text_field.dart`、`numeric_stepper.dart`、`selection_row.dart`、`datetime/*`（含 `custom_date_time_picker.dart` 的 `Colors.white60`），统一为主题色。
  - [x] 验证：各 BottomSheet、日期时间选择器、通用弹窗在深色下无白底/黑字问题。

- [x] Task 8: 全量扫描与收尾
  - [x] 全仓库扫描 `lib/` 中残留的 `Colors.white`、`Colors.black87`、`Colors.grey`、`Colors.red`、`Color(0xFF`，逐一确认是“允许保留的硬编码颜色”还是遗漏并修复。
  - [x] 在 `docs/version_goal/new_version/goal.md` 的“直接任务”加入“支持浅色/深色/跟随系统的全局深色主题，并适配所有页面”。
  - [x] 在 `docs/version_goal/new_version/summary.md` 记录用户可感知变化：设置页可切换深色主题，所有页面与统计图表适配深色。
  - [x] 输出一份“无用文件/代码清单”，仅列出重构后确认冗余的文件或代码片段，不执行删除，等待用户确认（本次清单为空）。

# Task Dependencies

- Task 2、Task 3、Task 4、Task 5、Task 6、Task 7 依赖 Task 1 完成（需要 `AppTheme.dark` 与主题接线）。
- Task 2~Task 7 之间无相互依赖，可并行执行，但同一文件只能由一个任务修改。
- Task 8 依赖 Task 2~Task 7 全部完成。
