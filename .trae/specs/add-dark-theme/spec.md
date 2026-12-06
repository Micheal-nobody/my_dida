# 全应用深色主题支持 Spec

## Why

应用目前只有 `AppTheme.light` 一套主题，`MaterialApp` 未提供 `darkTheme`，且设置页的“主题”选项虽然能写入 `SidebarConfig.theme`，却没有任何代码把它接入主题渲染。大量页面还直接写死 `Colors.white`、`Colors.black87`、`Colors.grey.shade*`，导致即使接入 `ThemeMode.dark`，页面依然是浅色底、深色文字，无法使用。

本需求让用户可以在设置页“偏好设置 → 主题”中切换浅色 / 深色 / 跟随系统，并让所有页面在深色下保持可读、统一。

## What Changes

- 在 `lib/core/themes/app_theme.dart` 新增 `AppTheme.dark(AppColorPalette)`，补齐 `CardTheme`、`AppBarTheme`、`DividerTheme`、语义色扩展等深色配置。
- `lib/main.dart` 的 `MaterialApp.router` 增加 `darkTheme`，并让 `themeMode` 来自 `SidebarConfigProvider.config.theme`（`system/light/dark` → `ThemeMode.system/light/dark`），设置页原对话框立即可见生效。
- 清理页面与组件中写死的浅色语义：白色卡片、黑色标题、灰色说明文字、浅灰分割线/输入框底色、红色危险操作等，统一改为 `ColorScheme` / `AppSemanticColors`。
- 为自定义绘制（习惯统计图、番茄钟图表、翻页时钟）和番茄钟全屏页补充随主题变化的颜色参数。
- 统一 AppBar 的取色来源：页面不再各自写 `backgroundColor: colorScheme.primary`，改由 `AppBarTheme` 提供；浅色主题仍保持 primary 蓝色顶栏，深色主题使用深色 surface 顶栏。
- 在 `docs/version_goal/new_version/goal.md` 纳入本任务，完成后在 `summary.md` 记录用户可感知变化。

**非目标**：不改变浅色主题的视觉风格（除修复“蓝色顶栏 + 黑色图标”这类随主题统一后不可避免的细微差异外）；不新增主题色板选择 UI；不调整业务逻辑、数据结构或路由。

## Impact

- 受影响能力：设置（主题切换）、任务、日历、习惯、番茄钟、共享 UI 组件、全局主题基础设施。
- 受影响代码：
  - 主题：`lib/core/themes/app_theme.dart`、`app_theme_controller.dart`、`extensions/app_semantic_colors.dart`
  - 入口：`lib/main.dart`
  - 设置：`lib/features/settings/`（`pages/settings_page.dart`、`pages/sidebar_settings_page.dart`、`pages/smart_lists_settings_page.dart`、`widgets/*`）
  - 任务：`lib/features/tasks/`（`pages/task_page.dart`、`pages/search_page.dart`、`pages/four_quadrants_page.dart`、`widgets/task/*`、`widgets/task/drawer/*`、`widgets/task_detail/*`、`widgets/add_task/*`、`widgets/search/*`、`widgets/selectors/*`）
  - 日历：`lib/features/calendar/`（`pages/calendar_page.dart`、`widgets/*`）
  - 习惯：`lib/features/habits/`（`pages/*`、`widgets/*`，含 `habit_summary_painters.dart`）
  - 番茄钟：`lib/features/pomodoro/`（`pages/*`、`widgets/*`，含 `pomodoro_charts.dart`、`flip_clock.dart`）
  - 共享：`lib/shared/widgets/`（`common_widgets.dart`、`base_bottom_sheet_layout.dart`、`datetime/*` 等）
- 数据：复用已有 `SidebarConfig.theme` 持久化，不改 Isar Schema，无需迁移。
- 文档：`docs/version_goal/new_version/goal.md`、`summary.md`。

## 设计约定

### 深色方案取值

- `surface`（Scaffold 背景）：`#121212`
- `surfaceContainerLowest`（卡片/浮层）：`#1E1E1E`
- `surfaceContainer`（输入框、次级容器）：`#262626`
- `surfaceContainerHighest`（分隔区域、禁用底）：`#333333`
- `onSurface`：`#E6E6E6`；`onSurfaceVariant`：`#B0B0B0`
- `outline`：`#6B6B6B`；`outlineVariant`：`#3A3A3A`
- `primary` 等强调色由 `ColorScheme.fromSeed(seedColor: palette.seedColor, brightness: Brightness.dark)` 生成，保证链接/选中态在深色底上对比度足够。
- `AppSemanticColors.dark()`：`success` / `warning` 使用浅色调（`Colors.green.shade300` / `Colors.orange.shade300`），`onSuccess` / `onWarning` 使用深色文字。
- 浅色主题的现有取值保持不变，仅抽取公共构造以减少重复。

### AppBar 规则

- 浅色：`AppBarTheme.backgroundColor = colorScheme.primary`、`foregroundColor = colorScheme.onPrimary`。
- 深色：`AppBarTheme.backgroundColor = colorScheme.surfaceContainer`、`foregroundColor = colorScheme.onSurface`。
- 页面中的 `AppBar` 不再显式设置 `backgroundColor`，图标/标题若需自定义颜色则使用 `colorScheme.onSurface`（浅色下与现状一致，深色下自动可读）。

### 允许保留的硬编码颜色（有意对比色，不随主题变化）

- 饱和色背景上的白色文字/图标：`calendar_entry_card.dart` 的条目文字、习惯编辑/跳过按钮图标、颜色选择器选中勾。
- 番茄钟沉浸模式（`TimerThemeMode.immersive`）的黑底白字。
- 翻页时钟的投影黑色。
- 数据本身的颜色（清单一默认色、任务优先级色、习惯色）。
- 图表数据系列色（红/橙/绿等分类色）。

## ADDED Requirements

### Requirement: 深色主题定义

系统 SHALL 在 `AppTheme` 中提供与浅色主题同构的 `dark(palette)` 方法，包含 `ColorScheme`、`scaffoldBackgroundColor`、`AppBarTheme`、`CardTheme`、`DividerTheme`、`CheckboxTheme`、`disabledColor` 与 `AppSemanticColors.dark()`。

#### Scenario: 深色主题可独立构造
- **WHEN** 调用 `AppTheme.dark(AppColorPalette.blue)`
- **THEN** 返回 `brightness == Brightness.dark` 的 `ThemeData`，且 `scaffoldBackgroundColor == colorScheme.surface`、`extension<AppSemanticColors>()` 非空

### Requirement: 主题模式切换生效

系统 SHALL 让 `MaterialApp.router` 的 `darkTheme` 使用 `AppTheme.dark`，`themeMode` 由 `SidebarConfig.theme` 映射得到，并在配置变更时立即重建界面。

#### Scenario: 从设置页切换为深色
- **WHEN** 用户在设置页“主题”中选择“深色”
- **THEN** 应用无需重启立即切换为深色主题，返回设置页仍显示“深色”

#### Scenario: 跟随系统
- **WHEN** 用户选择“自动”且系统切换为深色
- **THEN** 应用随系统显示深色主题

#### Scenario: 重启后保持
- **WHEN** 应用重启
- **THEN** 主题仍是上次选择的值（`SidebarConfig.theme` 已持久化）

### Requirement: 页面颜色语义化

所有业务页面与共享组件 SHALL 使用 `Theme.of(context).colorScheme`、`context.semanticColors` 或既有主题扩展取色，不得为背景/文字/边框写死浅色值（“允许保留的硬编码颜色”除外）。

#### Scenario: 深色下卡片与文字可读
- **WHEN** 应用处于深色主题并浏览设置、任务、日历、习惯、番茄钟页面
- **THEN** 卡片使用深色容器背景，标题使用 `onSurface`，说明文字使用 `onSurfaceVariant`，分割线使用 `outlineVariant`，不出现白底白字或黑字压深色底

#### Scenario: 危险操作使用语义错误色
- **WHEN** 深色下展示“删除数据/删除清单”等入口
- **THEN** 文字与图标使用 `colorScheme.error`，不再固定 `Colors.red`

### Requirement: 自定义绘制与特殊页面适配

图表、统计图、番茄钟全屏页 SHALL 从主题读取背景、网格、文字与描边颜色，并随主题切换刷新。

#### Scenario: 番茄钟统计图表深色可读
- **WHEN** 深色主题下查看番茄钟汇总页
- **THEN** 图表卡片为深色容器，标题/刻度/图例文字为浅色，环形图缺口颜色与卡片背景一致，无白色描边残留

#### Scenario: 习惯统计热力图深色可读
- **WHEN** 深色主题下查看习惯日/周/月统计
- **THEN** 网格底色、空白格、坐标文字使用主题色，已完成/跳过状态仍可区分

#### Scenario: 番茄钟全屏白底模式
- **WHEN** 深色主题下进入番茄钟全屏并处于白底模式
- **THEN** 背景为主题 surface 色、文字/按钮为对应 onSurface 色；切换到沉浸模式仍为黑底白字

## MODIFIED Requirements

### Requirement: 设置页主题选项

设置页“主题”项 SHALL 展示当前值（自动/浅色/深色），点击打开原有 `showThemeDialog`，选择后写入 `SidebarConfigProvider` 并驱动全局主题切换；不得再维护两套互不同步的主题状态。

## REMOVED Requirements

无。
