# Checklist

- [x] `AppTheme.dark(AppColorPalette)` 已实现，包含深色 `ColorScheme`、`scaffoldBackgroundColor`、`AppBarTheme`、`CardTheme`、`DividerTheme`、`CheckboxTheme`、`disabledColor` 与 `AppSemanticColors.dark()`。
- [x] `AppSemanticColors.dark()` 已实现并挂载到深色主题 `extensions`。
- [x] `MaterialApp.router` 已配置 `darkTheme`，`themeMode` 由 `SidebarConfig.theme` 映射（system/light/dark）。
- [x] 设置页“主题”选择后，应用无需重启立即切换主题，且重启后保持上次选择（复用 `SidebarConfig.theme` 持久化，`MyApp` 监听 `SidebarConfigProvider`）。
- [x] `AppThemeController` 不再维护与 `SidebarConfig` 冲突的第二套主题模式状态。
- [x] 设置页所有卡片、分割线、头像、弹窗在深色下使用主题色，无白底或黑字残留。
- [x] 任务模块（列表、看板、侧边栏、多选栏、任务详情、搜索、四象限）在深色下文字/背景对比正常，AppBar 不再硬编码 primary 背景。
- [x] 日历模块（月/周/3 天视图、日期头、时间轴、任务条目）在深色下清晰可读。
- [x] 习惯模块（列表、打卡弹窗、日/周/月统计、热力图绘制器）颜色来自主题，深色下可读。
- [x] 番茄钟模块（主页、全屏计时、统计图表、记录列表）颜色来自主题；沉浸模式仍为黑底白字。
- [x] 共享组件（图标选择器、BottomSheet 布局、日期时间选择器、通用弹窗）已改用主题色。
- [x] 全仓库扫描后，剩余的 `Colors.white` / `Colors.black87` / `Colors.grey` / `Colors.red` 均属于 spec 中“允许保留的硬编码颜色”。
- [x] `docs/version_goal/new_version/goal.md` 已纳入本任务。
- [x] `docs/version_goal/new_version/summary.md` 已记录用户可感知变化。
- [x] 未执行任何文件删除；如存在冗余文件/代码，已单独输出清单等待用户确认（本次清单为空）。
