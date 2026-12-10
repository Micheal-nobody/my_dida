# 侧边栏自定义区拖动排序实现计划

## Summary

为侧边栏「自定义清单区」（`drawer_body_section.dart#L76-86` 渲染的区域）增加拖动能力：

- 长按文件夹或清单 0.5 秒进入拖动；长按后松手且未移动时，弹出「编辑 / 删除」菜单。
- 文件夹与根级清单在 root 层共用一条顺序，可交错拖动排序；清单可拖入文件夹（追加到末尾），文件夹内清单可拖回 root 任意位置。
- 拖动时被拖条目跟随手指，目标插入位置上方显示一条 primary 色线段；拖到文件夹标题上时高亮该文件夹。
- 拖到侧边栏上下边缘时自动滚动。
- 不引入第三方依赖，复用项目已使用的 `LongPressDraggable` / `DragTarget`。

## Current State Analysis

- [drawer_body_section.dart](file:///e:/code/AndroidApp/my_dida/lib/features/tasks/widgets/task/drawer/drawer_body_section.dart) 用 `ListView` 组合智能清单、收集箱、标签与 `CustomListSubSection`，后者只渲染在自定义区，适合作为拖动作用域。
- [custom_list_sub_section.dart](file:///e:/code/AndroidApp/my_dida/lib/features/tasks/widgets/task/drawer/task_drawer_sub_section/custom_list_sub_section.dart) 当前按「全部文件夹 → 全部根级清单」两段渲染，二者顺序彼此独立；长按通过 `InkWell.onLongPress`（500ms 触发）直接弹菜单。
- [drawer_folder_section.dart](file:///e:/code/AndroidApp/my_dida/lib/features/tasks/widgets/task/drawer/drawer_folder_section.dart) 渲染文件夹标题与折叠子项，标题目前仅支持点击折叠。
- [drawer_checklist_tile.dart](file:///e:/code/AndroidApp/my_dida/lib/features/tasks/widgets/task/drawer/task_drawer_sub_section/drawer_checklist_tile.dart) 的 `DrawerCustomChecklistTile` 负责清单条目与长按回调，已记录 `_tapPosition`。
- [checklist_provider.dart](file:///e:/code/AndroidApp/my_dida/lib/features/checklist/providers/checklist_provider.dart) 暴露 `folders`、`rootChecklists`、`moveChecklist`、`reorderChecklists`、`reorderFolders`；缺少「文件夹与根级清单共用顺序」的数据。
- [checklist_organization_manager.dart](file:///e:/code/AndroidApp/my_dida/lib/features/checklist/services/checklist_organization_manager.dart) 是清单组织结构的唯一写入入口，已有事务 + 单次撤销（`_undo`）模式。
- 现有 `Checklist` / `ChecklistFolder` 的 `sortOrder` 是各自独立编号，无法表达交错顺序。
- 项目已在 [task_kanban_view.dart](file:///e:/code/AndroidApp/my_dida/lib/features/tasks/widgets/task/task_kanban_view.dart#L150-L197) 使用 `LongPressDraggable` + `DragTarget`，可复用同一套内置能力，无需新增依赖。

## Proposed Changes

### 1. 新增持久化的 root 统一顺序

**新增** `lib/features/checklist/models/checklist_root_order.dart`：

```dart
enum RootEntryKind { folder, checklist }

class RootEntry {
  final RootEntryKind kind;
  final int id;
  const RootEntry.folder(this.id) : kind = RootEntryKind.folder;
  const RootEntry.checklist(this.id) : kind = RootEntryKind.checklist;
  String get token => '${kind.name}:$id';
}

@Collection()
class ChecklistRootOrder {
  Id id = 0; // 单例
  List<String> entries = []; // 形如 ['folder:3', 'checklist:7']
}
```

- `RootEntry` 实现 `==` / `hashCode` / `tryParse(String)`。
- 运行 `dart run build_runner build --delete-conflicting-outputs` 生成 `checklist_root_order.g.dart`。
- 在 [locator.dart](file:///e:/code/AndroidApp/my_dida/lib/core/di/locator.dart#L300-L320) 的 `Isar.open` Schema 列表加入 `ChecklistRootOrderSchema`。

### 2. 组织管理器增加 root 顺序读写

修改 [checklist_organization_manager.dart](file:///e:/code/AndroidApp/my_dida/lib/features/checklist/services/checklist_organization_manager.dart)：

- `Future<List<RootEntry>> getRootEntries()`
  - 读取单例顺序记录，并与实际文件夹、根级非收集箱清单对账：
    - 保留仍存在且不重复的已存令牌，维持原顺序；
    - 缺失的文件夹按 `sortOrder` 追加，再追加缺失的根级清单（即首次升级时保持现有「文件夹在前」的视觉顺序）；
    - 丢弃失效令牌。
  - 对账结果与已存记录不一致时写回。
- `Future<void> reorderRootEntries(List<RootEntry> ordered)`
  - 校验令牌集合必须恰好等于当前全部文件夹 + 根级非收集箱清单，否则抛 `ChecklistException`（复用现有校验语义）。
  - 单个 Isar 事务写入顺序记录；`_undo` 恢复旧记录。
- `Future<void> moveChecklistToRootAt(int checklistId, int targetIndex)`
  - 校验非收集箱；在同一事务内把 `folderId` 置 `null`、`sortOrder` 追加到根级末尾，并把该清单令牌插入顺序记录的目标位置（索引按不含自身计算，`clamp` 到合法范围）；`_undo` 同时恢复 `folderId`、`sortOrder` 与顺序记录。
- 拖入文件夹复用现有 `moveChecklist(checklistId, folderId)`（追加到末尾）；移出后由 `getRootEntries` 对账清除旧令牌。

### 3. Provider 暴露统一顺序与拖动写入口

修改 [checklist_provider.dart](file:///e:/code/AndroidApp/my_dida/lib/features/checklist/providers/checklist_provider.dart)：

- 新增字段 `List<RootEntry> rootEntries = []`，在 `loadAllChecklistes()` 中于 `physicalChecklists` 之后加载：`rootEntries = await _organizationManager.getRootEntries();`
- 新增便捷查询：`ChecklistFolder? folderById(int id)`、`Checklist? rootChecklistById(int id)`。
- 新增写入方法（均通过 manager 后 `loadAllChecklistes()` 刷新）：
  - `reorderRootEntries(List<RootEntry> entries)`
  - `moveChecklistToRootAt(int checklistId, int targetIndex)`
  - `moveChecklistToFolder(int checklistId, int folderId)`
- 保留现有 `folders` / `rootChecklists` / `orderPhysicalChecklists` 不动，避免影响清单选择器等其它调用方。

### 4. 拖动数据与通用参数

**新增** `lib/features/tasks/widgets/task/drawer/sidebar_drag_data.dart`：

```dart
const Duration kSidebarDragDelay = Duration(milliseconds: 500);
const double kSidebarMenuMoveThreshold = 18.0;

sealed class SidebarDragData { const SidebarDragData(); }

class SidebarFolderDragData extends SidebarDragData {
  final ChecklistFolder folder;
}

class SidebarChecklistDragData extends SidebarDragData {
  final ChecklistRef checklist;
  final int? originFolderId;
}
```

### 5. 清单条目：长按 0.5s 拖动，松手未移动才弹菜单

修改 [drawer_checklist_tile.dart](file:///e:/code/AndroidApp/my_dida/lib/features/tasks/widgets/task/drawer/task_drawer_sub_section/drawer_checklist_tile.dart) 的 `DrawerCustomChecklistTile`：

- 新增可选参数：
  - `int? folderId`（所在文件夹，root 为 `null`）；
  - `void Function(Offset startPosition)? onDragStarted`；
  - `VoidCallback? onDragEnded`。
- 用 `LayoutBuilder` 取得条目宽度，外层包裹 `LongPressDraggable<SidebarDragData>`：
  - `delay: kSidebarDragDelay`（0.5 秒触发）；
  - `dragAnchorStrategy: pointerDragAnchorStrategy`（保证 `DraggableDetails.offset` 即指针全局坐标，供插入位置与阈值判断）；
  - `data: SidebarChecklistDragData(checklist: widget.checklist, originFolderId: widget.folderId)`；
  - `feedback`：`Material(elevation: 6)` + 与当前条目等宽的条目副本；
  - `childWhenDragging`：半透明条目；
  - `onDragStarted`：把 `_tapPosition` 上报给自定义区；
  - `onDragEnd`：上报结束；若 `(details.offset - _tapPosition).distance < kSidebarMenuMoveThreshold`，说明长按后原地松手，调用 `widget.onLongPress(_tapPosition)` 弹菜单。
- 移除 `InkWell.onLongPress`（避免 500ms 直接弹菜单），保留 `onTap`、`onTapDown`；`DrawerStaticChecklistTile` 不变。

### 6. 文件夹：可拖动、可接收清单

修改 [drawer_folder_section.dart](file:///e:/code/AndroidApp/my_dida/lib/features/tasks/widgets/task/drawer/drawer_folder_section.dart)：

- 新增参数：`onChecklistDropIntoFolder(int checklistId)`、`onDragStarted`、`onDragEnded`（透传给子条目）。
- 文件夹标题：
  - 用 `LayoutBuilder` + `LongPressDraggable<SidebarDragData>` 包裹，`data: SidebarFolderDragData(folder)`，参数同上；松手不弹菜单。
  - 标题同时作为 `DragTarget<SidebarDragData>`：
    - `onWillAcceptWithDetails`：仅接受 `SidebarChecklistDragData` 且 `originFolderId != 当前文件夹 id`；
    - 悬停时用 primary 色浅底高亮标题；
    - `onAcceptWithDetails` 调用 `onChecklistDropIntoFolder(checklist.id)`，由自定义区执行 `moveChecklistToFolder`。
- 将标题行内容抽成私有构建方法，供原件与拖动 `feedback` 复用。
- 子条目 `DrawerCustomChecklistTile` 传入 `folderId: widget.folder.id` 及拖动回调。

### 7. 自定义区：统一顺序渲染、插入指示线、自动滚动

修改 [custom_list_sub_section.dart](file:///e:/code/AndroidApp/my_dida/lib/features/tasks/widgets/task/drawer/task_drawer_sub_section/custom_list_sub_section.dart)：

- 渲染改为按 `widget.provider.rootEntries` 遍历：
  - `RootEntry.folder` → 查 `folderById`，渲染 `DrawerFolderSection`（子清单用 `checklistsInFolder`）；
  - `RootEntry.checklist` → 查 `rootChecklistById`，渲染 `DrawerCustomChecklistTile`。
  - 空态条件改为 `rootEntries.isEmpty`。
- 每个 root 条目包裹私有 `_RootOrderTarget`（`DragTarget<SidebarDragData>`）：
  - `onWillAcceptWithDetails` 恒为 true（文件夹与清单均可参与 root 排序）；
  - `onMove`：用 `GlobalKey` 取条目 `RenderBox`，以 `details.offset`（指针全局坐标）相对条目高度判断落在上半区还是下半区；
  - 条目上下各保留 2px 指示线槽位（透明），悬停时对应槽位显示 primary 色 2px 线段：
    - 上半区 → 显示在条目上方，插入索引为 `index`；
    - 下半区 → 显示在条目下方，插入索引为 `index + 1`；
  - `onLeave` 清除高亮；
  - `onAcceptWithDetails` 把 `data`、插入索引、`details.offset` 交给自定义区处理。
  - 嵌套的文件夹标题 `DragTarget` 优先命中，因此拖到标题上时走「移入文件夹」，不显示插入线。
- 根层落点处理 `_handleRootDrop(data, insertionIndex, dropOffset)`：
  - 若 `_dragStart` 非空且 `(dropOffset - _dragStart).distance < kSidebarMenuMoveThreshold`，视为原地松手，直接返回（菜单由条目自身弹出）；
  - `SidebarFolderDragData` 或 `originFolderId == null` 的清单：从当前 `rootEntries` 移除被拖条目，按「插入索引在移除前的位置」修正后插入，调用 `reorderRootEntries`；
  - `originFolderId != null` 的清单：调用 `moveChecklistToRootAt(id, insertionIndex)`（当前 root 列表不含该清单，索引即落点）。
- 状态回调：
  - `_dragStart`：条目 `onDragStarted` 时记录；
  - `onDragEnded`：清空 `_dragStart` 并停止自动滚动。
- 自动滚动：
  - `_handleDragMove(globalOffset)` 由各 `_RootOrderTarget.onMove` 与文件夹 `DragTarget` 的 move 共同调用；
  - 通过 `Scrollable.maybeOf(context)` 取 `position`，以 `Scrollable` 渲染框上下各 56px 为触发区；
  - 使用 `Timer.periodic(16ms)` 朝对应方向 `jumpTo`（每帧约 8px，`clamp` 到 `min/maxScrollExtent`），离开触发区或拖动结束即取消；
  - `dispose` 中取消定时器。

### 8. 测试与文档

- 扩展 [checklist_organization_manager_test.dart](file:///e:/code/AndroidApp/my_dida/test/services/checklist_organization_manager_test.dart)：
  - `Isar.open` 增加 `ChecklistRootOrderSchema`；
  - 首次 `getRootEntries` 对账：旧数据保持「文件夹在前、清单在后」，并写回记录；
  - `reorderRootEntries` 支持文件夹与清单交错排序、拒绝遗漏成员、`undoLastChange` 恢复；
  - `moveChecklistToRootAt`：从文件夹移回 root 指定位置，校验 `folderId`、顺序与撤销；
  - 拖入文件夹复用 `moveChecklist` 后，对账从 root 顺序中移除该清单。
- 文档：
  - `docs/database_schema.md`：补充 `ChecklistRootOrder` 单例的令牌格式与对账规则；
  - [goal.md](file:///e:/code/AndroidApp/my_dida/docs/version_goal/new_version/goal.md)：在「直接任务」新增本次需求；
  - 实现完成后按规范更新 `docs/version_goal/new_version/summary.md`（仅写用户可感知变化）。

### 9. 第三方库评估

不新增依赖。内置 `LongPressDraggable`（支持 `delay` 自定义 0.5 秒）与 `DragTarget` 已能满足「跟随手指 + 插入线 + 文件夹投放 + 自动滚动」；`reorderables` 等第三方库侧重同容器重排，对跨容器投放和自定义长按触发支持有限，引入收益不足以抵消依赖成本。

## Assumptions & Decisions

- root 顺序以新增单例集合为准，令牌格式 `folder:<id>` / `checklist:<id>`；不修改现有 `sortOrder` 语义，避免影响其它视图。
- 首次升级按旧视觉顺序（文件夹在前、根级清单按 `sortOrder` 在后）初始化；之后完全由拖动结果决定。
- 文件夹内清单仅支持拖回 root，不支持文件夹内部排序；拖入文件夹一律追加到末尾（与问题确认一致）。
- 长按菜单改为「长按 0.5 秒后原地松手」触发；长按后发生移动则执行拖动，不弹菜单。
- 备份/导入不写入 root 顺序；恢复后按对账规则回退为旧视觉顺序，属于可接受的布局信息丢失。
- 拖动只作用于自定义清单区，不影响智能清单、收集箱、标签、过滤器。

## Verification

1. `dart run build_runner build --delete-conflicting-outputs`
2. `dart format .`
3. `flutter analyze`
4. `flutter test`（重点关注 `checklist_organization_manager_test.dart`）
5. 手动验证：
   - 长按文件夹/清单 0.5 秒出现跟手浮层；原地松手弹出「编辑 / 删除」菜单；
   - 文件夹与根级清单可交错拖动，插入线为 primary 色；
   - 清单拖到文件夹标题高亮并松手后出现在文件夹末尾；
   - 文件夹内清单拖到 root 指定位置；
   - 拖到列表上下边缘自动滚动；
   - 重启应用后顺序保持。
