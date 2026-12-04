# 清理项目 TimeZone 残留代码 Spec

## Why

上一轮 Spec 已移除了 `TaskTimezone`、`TaskTimeDomain` 等显式任务时区领域对象，但底层实现中仍大量依赖 `DateTime.utc()` 伪装、`.toUtc()` 转换、`toBeijingTime` 扩展等时区技术手段。这些残留让代码仍隐含 UTC/本地时区二元语义，增加理解成本，且为未来引入真实时区问题埋下隐患。个人自用场景下，所有时间统一按设备本地时间处理即可。

## What Changes

### 核心：TaskTime 存储机制简化

将 `TaskTime` 的编码/解码从「UTC 时刻伪装本地值」改为「直接存本地时间戳」：
- `_encode` 从 `DateTime.utc(y,m,d,h,mi...).microsecondsSinceEpoch` 改为 `DateTime(y,m,d,h,mi...).microsecondsSinceEpoch`
- getter 从 `fromMicrosecondsSinceEpoch(value, isUtc: true)` 改为 `fromMicrosecondsSinceEpoch(value, isUtc: false)`

这一改动将导致已存储的 `TaskTime.startValue`/`endValue` 数值在新代码下偏移，旧任务的开始/结束时间会显示为错误时刻。**用户已明确不考虑向前兼容**。

### 代码层面清理

| 类别 | 清理内容 | 涉及文件数 |
|------|---------|-----------|
| `.toUtc()` | Task、TaskReminderPlan、TaskReminderService、ActiveReminderManager、DidaImportService 中所有 `.toUtc()` 调用 | ~7 |
| `DateTime.utc()` 构造 | 作为本地值容器的 `DateTime.utc(y,m,d,h,mi...)` 全部改为 `DateTime(y,m,d,h,mi...)` | ~5 |
| `isUtc: true` | `fromMicrosecondsSinceEpoch` / `fromMillisecondsSinceEpoch` 中的 `isUtc: true` 改为 `false` 或去掉参数 | ~3 |
| `toBeijingTime` 扩展 | 删除 `DateOnly.toBeijingTime` 扩展，调用处改为 `DateTime.now()` | ~5 |
| `DateTime.tryParse().toUtc()` | DidaImportService._date 去掉 `.toUtc()` | 1 |
| `_localWall` 伪装 | DidaImportService._localWall 改为直接返回 `DateTime(local.year, local.month, ...)` | 1 |

### 明确保留

以下代码**不在本次清理范围**：
- `notification_service.dart` 中的 `timezone` / `flutter_timezone` 包导入和 `tz.local`、`tz.TZDateTime.from(dateTime, tz.local)`：这是 `flutter_local_notifications` 向操作系统注册本地通知所必需的，不是任务时区
- `DateTime.now()`、`DateTime()`、`DateTime.fromMillisecondsSinceEpoch()`（无 isUtc 参数）、`.difference()`、`.add()`、`.subtract()`、`.toIso8601String()`：这些是 Dart DateTime 基础 API，与时区概念无关

## Impact

- 受影响的持久化数据：Isar 中 `TaskTime.startValue`、`TaskTime.endValue`、`Task.createdAt`、`Task.completedAt`、`TaskReminderPlan.triggerAt` 等存储的时间戳数值。旧数据因编码方式变化将产生偏移（约等于用户设备时区偏移量，如 UTC+8 差 8 小时）。
- 受影响的模型文件：`task_time.dart`、`task.dart`、`task_reminder_plan.dart`
- 受影响的服务文件：`task_schedule_domain.dart`、`task_reminder_service.dart`、`active_reminder_manager.dart`、`dida_import_service.dart`
- 受影响的 UI 文件：`task_schedule_editor.dart`、`task_date_time_picker.dart`、`calendar_widget.dart`、`add_habit_dialog.dart`、`edit_habit_dialog.dart`
- 工具文件：`time_utils.dart`（删除 `toBeijingTime` 扩展）
- 测试文件：所有使用 `DateTime.utc()` 构造测试时间的测试文件
- 文档：`goal.md`、`summary.md` 需确认是否需更新

## Acceptance Criteria

### AC-1: TaskTime 使用本地时间戳存储

**type: rule**

`TaskTime._encode` SHALL 使用 `DateTime(y, m, d, h, mi, s, ms, us)` 本地时间构造函数而非 `DateTime.utc()` 生成编码值；getter SHALL 使用 `DateTime.fromMicrosecondsSinceEpoch(value, isUtc: false)` 解码。

**验证方式**: 读取 `task_time.dart` 源码，确认不存在 `DateTime.utc(` 和 `isUtc: true` 字样。

### AC-2: 不存在 `.toUtc()` 调用

**type: rule**

`lib/` 目录下（不含 `notification_service.dart`）SHALL 不存在 `.toUtc()` 调用。

**验证方式**: `grep -r "\.toUtc()" lib/` 确认匹配结果为空（排除 notification_service）。

### AC-3: 不存在 `DateTime.utc()` 作为值容器

**type: rule**

`lib/` 目录下（不含测试）SHALL 不存在 `DateTime.utc(y, m, d, ...)` 形式的调用（将年月日时分秒填入 UTC 构造的伪装手法）。

**验证方式**: `grep -r "DateTime\.utc(" lib/` 确认匹配结果为空。

### AC-4: toBeijingTime 扩展已删除

**type: rule**

`DateOnly` 扩展 SHALL 不包含 `toBeijingTime` getter；`lib/` 目录下 SHALL 不存在对 `toBeijingTime` 的调用。

**验证方式**: 读取 `time_utils.dart` 确认 `toBeijingTime` 已删除；`grep -r "toBeijingTime" lib/` 结果为空。

### AC-5: 提醒触发时间统一用本地时间比较

**type: rule**

`ActiveReminderManager`、`TaskReminderService`、`TaskReminderPlan` SHALL 直接使用 `DateTime.now()` 与存储的时间进行比较，不再通过 `.toUtc()` 或 UTC 标记做中间转换。

**验证方式**: 读取这三个文件源码，确认时间比较/触发逻辑不依赖 UTC 转换。

### AC-6: DidaImportService 直接写入本地时间

**type: rule**

`DidaImportService._date` SHALL 返回解析后的本地时间（无 `.toUtc()`）；`_localWall` SHALL 返回 `DateTime(local.year, local.month, local.day, local.hour, local.minute, local.second, local.millisecond, local.microsecond)` 本地时间。

**验证方式**: 读取 `dida_import_service.dart` 确认。

### AC-7: NotificationService 中的 timezone 包保留不动

**type: rule**

`notification_service.dart` SHALL 保持 `timezone`、`flutter_timezone` 依赖不变，`tz.local` 初始化和 `toTzDateTime()` 方法保持原样。

**验证方式**: 读取 `notification_service.dart` 确认相关代码未被修改。

### AC-8: 所有测试通过

**type: rule**

`flutter test` SHALL 全部通过，测试中的 `DateTime.utc()` 构造 SHALL 已全部替换为 `DateTime()` 本地构造。

**验证方式**: 运行 `flutter test`。

### AC-9: 静态分析无错误

**type: rule**

`flutter analyze` SHALL 无 warning 和 error。

**验证方式**: 运行 `flutter analyze`。

### AC-10: 全局搜索确认残留清理

**type: rule**

`grep -rn "toUtc\|\.utc(\|toBeijingTime\|isUtc: true" lib/` 结果中 SHALL 仅包含 `notification_service.dart` 内的 `timezone` 包 import（不含 `DateTime.utc`、`.toUtc`、`toBeijingTime`、`isUtc: true` 字样）。

**验证方式**: 全局搜索。

### AC-11: 最终代码质量

**type: rubric**

| 维度 | 评分 |
|------|------|
| 低 | 存在编译错误或运行时时间偏移 bug |
| 中 | 编译通过、测试通过，但 `toUtc()` 调用仍残留于个别非核心路径 |
| 高 | 编译/测试全通过，`lib/` 下除 `notification_service.dart` 外无任何时区残留，时间处理逻辑简洁直观 |

**Pass threshold**: rubric score ≥ 2 (high)

