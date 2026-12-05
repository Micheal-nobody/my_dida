# 任务多选、批量操作与 Markdown 导出

## Context

任务页目前只支持逐项打开详情、滑动完成或删除，无法一次处理多个任务。本次在列表和看板中统一加入长按多选，支持批量删除、修改日期、优先级、标签、Checklist，并将选中任务导出为一个 UTF-8 Markdown 文件。

已确认的需求边界：

- 先将该需求加入 `docs/version_goal/new_version/goal.md` 的“直接任务”。
- 批量标签采用“统一替换”，不追加到各任务原有标签。
- 批量日期只修改日历日期，保留各任务的时刻、全天属性、重复规则与提醒；无日期任务设置为目标日全天。
- Markdown 元数据使用英文 key：`date`、`priority`、`tags`、`checklist`。

## 实施方案

### 1. 多选状态与页面交互

- 在 `TaskPageProvider` 维护选中任务 ID 集合，提供开始选择、切换选择、退出选择、选中判断和选中任务快照；最后一个任务取消选中时自动退出多选。
- 当前任务流更新时移除已不存在的选中 ID，切换清单时清空选择，避免对不可见或已失效任务执行操作。
- 在 `TaskPage` 多选时替换普通 AppBar，显示关闭按钮和选中数量，隐藏浮动新增按钮，并通过 `PopScope` 让返回键优先退出多选。
- 页面底部新增 `TaskBatchActionBar`，提供日期、优先级、标签、Checklist、导出和删除入口；操作完成后退出多选，失败时通过现有消息服务提示。
- `TaskCard` 增加多选状态、选中底色和选择复选框。普通模式点击仍打开详情、长按进入多选；多选模式点击卡片切换选中状态。
- `DismissibleTaskWrapper` 在多选模式下不启用滑动完成、还原或删除。
- 看板保留拖拽能力，但改为由显式拖拽手柄触发，卡片其余区域的长按用于多选；多选模式下禁用拖拽，避免两个长按手势竞争。

### 2. 批量任务操作

新增 `TaskBatchService`，组合现有领域服务并注册到 `locator.dart`，不让页面直接操作仓储：

- 日期：使用日期选择器选择单个日历日；逐项通过 `TaskScheduleService.scheduleOf/reschedule` 更新 `TaskTime`，平移开始与结束时间的日期部分并保留原时刻和提醒。无日期任务创建目标日的全天排期。
- 优先级：复用 `TaskPrioritySelector`，逐项调用 `TaskClassificationService.setPriority`。
- 标签：复用 `TagPickerDialog`，初始选择为空并明确提示“统一替换”，逐项调用 `TaskClassificationService.replaceTags`。
- Checklist：复用 `ChecklistSelector` 和 `ChecklistSelection`，调用 `TaskOrganizationService.moveTree`，保留任务树及目标列归属校验。
- 删除：复用 `DialogUtils` 显示包含任务数量的确认框；普通清单调用 `TaskTrashService.moveToTrash`，垃圾箱内沿用现有逐项删除语义，调用 `deletePermanently`。
- 对移动和删除，若父子任务同时被选中，只处理最上层选中节点，避免重复移动任务树或意外解除父子关系；导出仍只包含用户明确选中的任务。
- 可支持 `expectedRevision` 的更新传入任务快照 revision，避免批量操作覆盖并发编辑。

### 3. Markdown 生成与保存

新增纯 Dart `TaskMarkdownExporter` 负责格式化，界面层复用 `data_management_dialogs.dart` 中 `FilePicker.saveFile` 的保存模式：

- 所有选中任务写入同一个 `.md` 文件，顺序与当前页面分组展开后的顺序一致。
- 每个任务依次输出一级标题、四行元数据、空行和原始 Markdown 描述；任务之间保留一个空行。
- 标题中的换行折叠为空格，确保始终是一级标题；描述正文不做 Markdown 转义或清理。
- `date`：全天使用 `yyyy-MM-dd`，具体时间使用 `yyyy-MM-dd HH:mm`；存在结束时间时在同一值中输出完整起止时间；无日期保留为 `date:`。
- `priority` 使用 `TaskPriority.label`，`tags` 使用英文逗号分隔，`checklist` 使用当前 Checklist 名称；空标签保留为 `tags:`。
- 默认文件名为 `tasks_yyyyMMdd_HHmmss.md`，使用 UTF-8 编码和 `.md` 扩展名；用户取消保存时不修改选择状态，成功或失败均给出页面提示。

单个任务输出形态：

```markdown
# 任务名称
date:2026-12-05 09:00
priority:高优先级
tags:工作,重要
checklist:收集箱

任务描述原文
```

## 关键文件

- 修改：`lib/features/tasks/pages/task_page.dart`
- 修改：`lib/features/tasks/providers/task_page_provider.dart`
- 修改：`lib/features/tasks/widgets/task/task_card.dart`
- 修改：`lib/features/tasks/widgets/task/dismissible_task_wrapper.dart`
- 修改：`lib/features/tasks/widgets/task/task_kanban_view.dart`
- 新增：`lib/features/tasks/widgets/task/task_batch_action_bar.dart`
- 新增：`lib/features/tasks/services/task_batch_service.dart`
- 新增：`lib/features/tasks/services/task_markdown_exporter.dart`
- 修改：`lib/features/tasks/widgets/task_detail/dialogs/tag_picker_dialog.dart`，仅增加可选标题以说明统一替换语义
- 修改：`lib/core/di/locator.dart` 和测试 harness，接入批量服务
- 修改：`docs/version_goal/new_version/goal.md`，开始前纳入需求
- 修改：`docs/version_goal/new_version/summary.md`，完成后记录用户可感知变化

## 验证

1. 扩充 `task_page_provider_test.dart`：进入/退出多选、切换选中、最后一项取消、任务流修剪、切换清单清空。
2. 新增批量服务测试：统一替换标签、批量优先级、日期平移且保留时刻/提醒、移动任务树、普通删除与永久删除语义。
3. 新增 Markdown 单元测试：单个文件顺序、英文 key、中文 UTF-8、空日期/标签、起止时间、原始描述及标题换行。
4. 增加列表和看板 widget 测试：长按进入多选、点击切换选择、选择模式禁用滑动和拖拽、普通点击仍打开详情。
5. 运行相关定向测试、`flutter test`、`flutter analyze`，并格式化本次改动文件。
6. 手动验证：跨分组选择、父子任务同时选择、返回键退出、取消/成功导出，以及列表和看板原有点击、滑动、拖拽行为。
