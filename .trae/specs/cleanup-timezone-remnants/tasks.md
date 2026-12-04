# Tasks

## Task 1: 简化 TaskTime 存储机制（核心）

- **AC**: AC-1
- **优先级**: high
- **依赖**: 无

### 实现

#### 1.1 修改 `TaskTime._encode`：UTC → 本地构造

将 `task_time.dart` 中两处 `_encode` 里的 `DateTime.utc(value.year, ...)` 改为 `DateTime(value.year, ...)`。

#### 1.2 修改 getter 解码：isUtc: true → isUtc: false

将 `startTime` 和 `endTime` getter 中的 `DateTime.fromMicrosecondsSinceEpoch(startValue!, isUtc: true)` 改为 `DateTime.fromMicrosecondsSinceEpoch(startValue!, isUtc: false)`。

#### 1.3 修改 validate 中的 DateTime.utc()

`validate()` 中用于全天日期比较的 `DateTime.utc(...)` 改为 `DateTime(...)`。

#### 1.4 运行 build_runner

`dart run build_runner build --delete-conflicting-outputs` 重新生成 Isar 代码。

### Test Requirements

| 类型 | 内容 |
|------|------|
| rule | `task_time.dart` 中不存在 `DateTime.utc(` 和 `isUtc: true` 字样 |
| rule | build_runner 执行成功，无错误 |
| rule | 新代码可编译通过（后续 Task 编译验证） |

---

## Task 2: 清理领域服务中的 DateTime.utc()

- **AC**: AC-3
- **优先级**: high
- **依赖**: Task 1

### 实现

#### 2.1 `task_schedule_domain.dart`

`moveToWallTime` 方法中的 `DateTime.utc(targetWallTime.year, ...)` → `DateTime(targetWallTime.year, ...)`
`projectOccurrence` 方法中的 `DateTime.utc(occurrenceDate.year, ...)` → `DateTime(occurrenceDate.year, ...)`

#### 2.2 `task_schedule_editor.dart`

`_wall` 静态方法中的 `DateTime.utc(date.year, ...)` → `DateTime(date.year, ...)`

### Test Requirements

| 类型 | 内容 |
|------|------|
| rule | 这两个文件中不存在 `DateTime.utc(` 调用 |

---

## Task 3: 清理模型和服务中的 `.toUtc()` 调用

- **AC**: AC-2, AC-5
- **优先级**: high
- **依赖**: Task 1

### 实现

#### 3.1 `task.dart`

- 构造函数中 `createdAt = (initialCreatedAt ?? DateTime.now()).toUtc()` → `createdAt = (initialCreatedAt ?? DateTime.now())`
- `completedAt?.toUtc() ?? (isDone ? DateTime.now().toUtc() : null)` → `completedAt ?? (isDone ? DateTime.now() : null)`
- `set isDone` 中 `completedAt = value ? (completedAt ?? DateTime.now().toUtc()) : null` → `completedAt = value ? (completedAt ?? DateTime.now()) : null`

#### 3.2 `task_reminder_plan.dart`

构造函数中 `triggerAt = triggerAt.toUtc()` → `triggerAt = triggerAt`（或直接不转换，因为 plan.triggerAt 将直接用本地时间）

#### 3.3 `task_reminder_service.dart`

- `comparisonTime = (now ?? DateTime.now()).toUtc()` → `comparisonTime = now ?? DateTime.now()`
- `triggerAt = localTrigger.toUtc()` → `triggerAt = localTrigger`（全天提醒分支）
- `triggerAt = configuration.triggerAt!.toUtc()` → `triggerAt = configuration.triggerAt!`（snoozed 分支）
- 注意：`timedTask` 分支中的 `DateTime(base.year, ...)` 构造**保持不变**（已经是本地构造），只需去掉 `.toUtc()`

#### 3.4 `active_reminder_manager.dart`

- snooze: `triggerAt: DateTime.now().add(duration).toUtc()` → `triggerAt: DateTime.now().add(duration)`
- `_markPastRemindersAsReminded`: 去掉所有 `.toUtc()` 调用，`DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)` 改为 `DateTime(1970)` 或 `DateTime.fromMillisecondsSinceEpoch(0, isUtc: false)`
- `_checkReminders`: 去掉 `DateTime.now().toUtc()` → `DateTime.now()`
- `_refreshForegroundTimer`: 去掉 `DateTime.now().toUtc()` → `DateTime.now()`

#### 3.5 `dida_import_service.dart`

- `_date`: `DateTime.tryParse(normalized)?.toUtc()` → `DateTime.tryParse(normalized)`
- `_localWall`: `DateTime.utc(local.year, ...)` → `DateTime(local.year, ...)`，且整个方法的调用链需检查是否还需要 `.toLocal()` 中间转换

### Test Requirements

| 类型 | 内容 |
|------|------|
| rule | 这 5 个文件中不存在 `.toUtc()` 调用 |
| rule | 时间比较/触发逻辑直接使用 `DateTime.now()` 与存储值比较 |

---

## Task 4: 清理 toBeijingTime 扩展及调用

- **AC**: AC-4
- **优先级**: medium
- **依赖**: 无（可独立进行）

### 实现

#### 4.1 删除扩展方法

`time_utils.dart` 中删除 `DateTime get toBeijingTime => toUtc().add(const Duration(hours: 8));`。

#### 4.2 替换所有调用

将以下文件中的 `DateTime.now().toBeijingTime` 替换为 `DateTime.now()`：
- `task_date_time_picker.dart` (2 处)
- `calendar_widget.dart` (2 处)
- `add_habit_dialog.dart` (1 处)
- `edit_habit_dialog.dart` (1 处)

### Test Requirements

| 类型 | 内容 |
|------|------|
| rule | `time_utils.dart` 中不存在 `toBeijingTime` |
| rule | `grep -r "toBeijingTime" lib/` 结果为空 |

---

## Task 5: 更新所有测试文件

- **AC**: AC-8
- **优先级**: high
- **依赖**: Task 1, Task 2, Task 3, Task 4

### 实现

将所有测试文件中作为本地时间容器使用的 `DateTime.utc(y, m, d, h, mi, ...)` 替换为 `DateTime(y, m, d, h, mi, ...)`。

需要修改的测试文件（根据搜索结果）：
- `test/unit/task_schedule_lifecycle_test.dart`
- `test/unit/task_schedule_editor_adapter_test.dart`
- `test/unit/task_schedule_domain_test.dart`
- `test/unit/task_reminder_time_experience_test.dart`
- `test/unit/dida_import_service_test.dart`
- `test/task_service_test.dart`
- `test/task_mutation_result_test.dart`
- `test/unit/task_organization_model_test.dart`
- 以及其他可能涉及 TaskTime 构造的测试文件

注意：
- 测试中的 `.toUtc()` 断言也要去掉（如 `expect(reloaded.completedAt!.toUtc(), completedAt)` → `expect(reloaded.completedAt, completedAt)`）
- 如果测试中是为了构造**真实 UTC 时刻**（而非本地值容器），则保留 `DateTime.utc()` — 但根据之前的搜索，项目中所有 `DateTime.utc()` 用法都是本地值容器伪装

### Test Requirements

| 类型 | 内容 |
|------|------|
| rule | 所有测试文件中，`DateTime.utc(` 仅存在于为了构造真实 UTC 时刻的场景（预计本次无此类用法） |
| rule | 测试中对 `.toUtc()` 的断言已清理 |

---

## Task 6: 格式化、静态分析、测试

- **AC**: AC-7, AC-8, AC-9, AC-10
- **优先级**: high
- **依赖**: Task 1–5 全部完成

### 实现

#### 6.1 确认 NotificationService 未被修改

读取 `notification_service.dart` 确认 timezone 相关代码保持原样。

#### 6.2 格式化

`dart format .`

#### 6.3 静态分析

`flutter analyze`

#### 6.4 运行测试

`flutter test`

#### 6.5 全局搜索验证

```bash
grep -rn "toUtc\|\.utc(\|toBeijingTime\|isUtc: true" lib/
```

确认结果中：
- 不含 `DateTime.utc(`
- 不含 `.toUtc()`
- 不含 `toBeijingTime`
- 不含 `isUtc: true`
- 仅可接受 `notification_service.dart` 中的 `timezone` 包 import（不含上述字样）

#### 6.6 生成无用文件/代码清单

列出本次重构后判定为冗余的文件或代码片段（如有），**不执行删除**，由用户确认后再处理。

### Test Requirements

| 类型 | 内容 |
|------|------|
| rule | `dart format .` 无错误 |
| rule | `flutter analyze` 无 error、无 warning |
| rule | `flutter test` 全部通过 |
| rule | 全局搜索通过 |
| rubric | 最终代码质量评分 ≥ 2（见 AC-11） |

---

## Task Dependencies

```
Task 4 (toBeijingTime)  ──────────────┐
                                       ├──→ Task 5 (测试) ──→ Task 6 (验证)
Task 1 (TaskTime 核心) ──→ Task 2 (领域服务) ──┘
                         └──→ Task 3 (模型/服务 .toUtc()) ──┘
```

- Task 1 为基础，Task 2/3/5 依赖它
- Task 4 可独立进行
- Task 5 依赖 Task 1-4（测试中的时间构造必须与新实现匹配）
- Task 6 依赖全部

## 执行顺序建议

1. Task 1（核心存储机制，改动集中）
2. Task 4（toBeijingTime，改动简单可并行）
3. Task 2 + Task 3（按依赖 Task 1）
4. Task 5（测试更新）
5. Task 6（全部验证）
