# 番茄钟运行时会话模块拆分 实施计划

## 仓库调研结论

### 当前结构
- `pomodoro_engine.dart` 729 行，单一类 `PomodoroEngineImpl` 实现三个接口：`PomodoroSessionController`（运行时状态机）、`PomodoroSettings`（配置读写）、`PomodoroHistoryQuery`（预设/记录 CRUD）
- `pomodoro_engine_interfaces.dart` 三个接口已独立定义，这本身就是拆分信号
- Engine 通过 GetIt 单例注册，`PomodoroProvider`（ChangeNotifier）持有 `EngineManager` mixin 转发全部方法
- 测试入口：`pomodoro_engine_test.dart` 的 `createEngine()` 直接构造 `PomodoroEngineImpl`，依赖 `@visibleForTesting` 的 `lastTickTimeForTesting` 和 `persistFuture`

### 职责切分边界（已验证的自然分割）

| 职责 | 归属 | 状态 |
|---|---|---|
| PomodoroTicker 状态机 (start/pause/resume/abandon/skipBreak) | Session | 有状态 |
| Timer 秒级 tick + catch-up | Session | 有状态 |
| PomodoroSessionState 快照持久化 & 冷启动恢复 | Session | 有状态 |
| 运行中通知调度（schedule/cancel/发送阶段完成通知） | Session | 有状态 |
| associatedTask / activePomodoro 关联 | Session | 有状态 |
| WidgetsBindingObserver resume 恢复 | Session | 有状态 |
| EventBus PomodoroTaskCompletedEvent 触发 | Session | 有状态 |
| PomodoroConfig Isar 读写 (focusMin 等持久化) | ConfigService | 无状态 |
| updateSettings 中 ticker 运行时配置（focusMin 等） | Session 接收更新，ConfigService 持久化 | — |
| PomodoroRepository CRUD (addPreset/deletePreset/updatePreset) | ConfigService | 无状态 |
| PomodoroRecordStats 查询 (daySummary/weekSummary/...) | ConfigService 委托 | 无状态 |
| Notification ID 获取（pomodoro 通知身份） | Session | 有状态（但实际可提取为独立方法） |

### `PomodoroSettings` 的特殊处理
该接口混合了两类设置：
- **运行时设置**（影响 ticker，Session 拥有）：`focusMinutes`、`shortBreakMinutes`、`longBreakMinutes`、`longBreakInterval`、`autoCompletedTask`
- **非运行时设置**（纯持久化，ConfigService 拥有）：`isWakelockEnabled`、`immersivePageIndex`

`updateSettings` 实现中 runtime 字段先写 Config 再写 ticker；拆分后由 Facade 协调两边写入顺序不变。

---

## 文件与模块变更

### 新建文件
- `lib/features/pomodoro/services/pomodoro_session.dart` — PomodoroSession 类
- `lib/features/pomodoro/services/pomodoro_config_service.dart` — PomodoroConfigService 类

### 修改文件
- `lib/features/pomodoro/services/pomodoro_engine.dart` — 从 729 行精简为 Facade（约 150 行），删除 `PomodoroEngineImpl` 的状态持有和业务实现
- `lib/core/di/locator.dart` — 新增 Session + ConfigService 注册，调整 Engine 构造参数
- `test/unit/pomodoro_engine_test.dart` — 调整 createEngine() 辅助函数，确保现有测试覆盖 Session 逻辑
- `lib/features/pomodoro/providers/mixin/pomodoro_engine_getter_mixin.dart` — 无改动（Facade 仍实现完整 Engine 接口）

### 不需改动
- `pomodoro_engine_interfaces.dart`（接口定义不变）
- `pomodoro_ticker.dart`
- `pomodoro_provider.dart`
- EngineManager mixin

---

## 实施步骤

### Step 1：创建 PomodoroSession（有状态运行时）

**新建** `lib/features/pomodoro/services/pomodoro_session.dart`

从 `PomodoroEngineImpl` 搬入以下内容：
- 字段：`_ticker`、`_tickerSubscription`、`_timer`、`_associatedTask`、`_activeCustomPomodoro`、`_customPomodoros`（preset 列表也给 Session 持有，因为 `setActivePomodoro` 需要读取当前列表）、`_lastTickTime`、`_isCatchingUp`、`_restorationComplete`、`_latestPersist`、`_isDisposed`、`_stateChangesController`、`_pomodoroConfig`（当前 runtime 配置副本）、`_initializationFuture`
- State getter 全部从 `_ticker` 转发：`duration`、`totalDuration`、`status`、`isRunning`、`isPaused`、`awaitingNextPhase`、`completedPomodoroCount`、`startTime`
- 方法：`start()`、`pause()`、`resume()`、`abandon()`、`finishFocusEarly()`、`skipBreak()`、`selectFocus/ShortBreak/LongBreak()`、`setAssociatedTask()`、`setActivePomodoro()`
- 私有：`_startTimer()`、`_stopTimer()`、`_performTick()`、`_handlePomodoroEvent()`、`_persistSession()`、`_restoreSession()`、`_notifyStateChanged()`、`_scheduleCurrentSessionNotification()`、`_cancelScheduledNotification()`、`_sendNotification()`、`_scheduleNotification()`、`_performTick()`、`_resolveTask()`、`_getChecklistName()`
- `_init()` 简化：只需加载 customPomodoros + 从 ConfigService 同步运行时配置 + restoreSession（原先的 `loadConfig` 由 Session 从 ConfigService 拿初始值）
- WidgetsBindingObserver mixin + `didChangeAppLifecycleState()`
- `dispose()`、`stateChanges` Stream、`initialization` Future
- `@visibleForTesting` 的 `lastTickTimeForTesting` getter/setter、`persistFuture` getter

**Session 依赖**：
- `PomodoroRecordRepository`（写番茄记录）
- `PomodoroRepository`（读预设列表）
- `EventBus`（PomodoroTaskCompletedEvent）
- `NotificationService`（调度/取消/发送通知）
- `ChecklistRepository`（取清单名显示）
- `Isar`（SessionState 快照持久化）
- `NotificationRepository?`（取 pomodoro 通知身份）

**Session 不暴露接口**：它是实现类，Facade 持有它。Session 的公开 API 就是 Engine 转发的那些方法。

### Step 2：创建 PomodoroConfigService（无状态配置 + CRUD）

**新建** `lib/features/pomodoro/services/pomodoro_config_service.dart`

从 `PomodoroEngineImpl` 搬入：
- 方法：`loadPomodoros()`、`addPomodoro()`、`deletePomodoro()`、`updatePomodoro()`
- 方法：`getPomodoroTodayMinutes()`、`getPomodoroPresetStats()`、`getCompletedPomodoroRecords()`、`addRecord()`、`deleteRecord()`
- 方法：`getDaySummary()`、`getWeekSummary()`、`getMonthSummary()`、`getAllSummary()`
- 方法：`updateSettings()` 中 **配置读写部分**（Isar 写入 + config 对象更新，runtime ticker 更新交给 Session）
- 方法：`updateWakelockEnabled()`、`updateImmersivePageIndex()`
- 方法：`loadConfig()`（从 Isar 读初始 PomodoroConfig）

**ConfigService 依赖**：
- `PomodoroRepository`
- `PomodoroRecordRepository`
- `Isar`
- 内部持有 `PomodoroRecordStats`

**ConfigService 对外暴露**：
- Config 字段 getter（wakelockEnabled、immersivePageIndex、customPomodoros 列表 getter 可选暴露）
- HistoryQuery 全量方法
- Config 写方法

### Step 3：重写 PomodoroEngineImpl 为 Facade

**修改** `pomodoro_engine.dart`

原 729 行变为 ~150 行 Facade：
- 持有两个字段：`final PomodoroSession _session`、`final PomodoroConfigService _configService`
- 构造函数接收这两个（或各自依赖在内部创建）
- 所有 getter 转发到 session 或 configService（wakelock、immersivePageIndex、customPomodoros 来自 configService）
- 所有 Session 方法直接转发
- 所有 ConfigService 方法直接转发
- `updateSettings()` 特殊处理：
  1. 调用 `_configService.updateConfigPersistent(focusMin, shortMin, longMin, interval, autoComp)` —— Isar 写入 + config 对象更新
  2. 调用 `_session.applyRuntimeSettings(focusMin, shortMin, longMin, interval, autoComp)` —— ticker.updateSettings
  3. _notifyStateChanged（Session）
- `initialization` 等待 session + configService 双方初始化完成
- `dispose()` 调用 session.dispose()，configService 不需要 dispose（无状态）

### Step 4：更新 DI 注册

**修改** `locator.dart`

- 新增 `registerFactory<PomodoroSession>(...)` 和 `registerFactory<PomodoroConfigService>(...)`
- 修改 `PomodoroEngine` 注册：Facade 接收 Session 和 ConfigService，各自从 getIt 获取依赖
- 保持 `PomodoroProvider` 注册不变

### Step 5：更新测试

**修改** `test/unit/pomodoro_engine_test.dart`

- `createEngine()` 辅助函数改为先构造 Session + ConfigService，再构造 Facade
- 原测试直接调用 engine.persistFuture / lastTickTimeForTesting：Facade 转发给 Session，测试无需改动
- 原测试覆盖的业务路径（恢复、提前放弃、完成通知、Session 持久化）都走 Facade → Session，不变

### Step 6：验证

- `flutter analyze` 零警告
- `flutter test test/unit/pomodoro_engine_test.dart test/pomodoro_provider_test.dart`
- `flutter test` 全量测试（预期 306+ 通过）

---

## 依赖与考虑

1. **EventBus 触发顺序**：Session 在 FocusComplete 时触发 `PomodoroTaskCompletedEvent`，这个逻辑搬入 Session 不改变顺序
2. **CustomPomodoros 列表**：Session 的 `setActivePomodoro`、`selectFocus` 默认值回退需要知道有哪些预设。两种选择：a) ConfigService 暴露 getter，Session 通过 Facade 拿；b) Session 持有一个自己的副本，ConfigService 变更时通知它。选 a —— Facade 在 `loadPomodoros` 完成后同时刷新 Session 的列表（或 Session 从 ConfigService 拉）
3. **initialization Future**：Facade 等待 session + configService 都初始化完成后再 resolve
4. **Notification ID**：`_pomodoroNotificationId` 在 Session 中获取，是运行时依赖，没问题
5. **@visibleForTesting 迁移**：`persistFuture`、`lastTickTimeForTesting` 从 Engine 搬到 Session，Facade 转发
6. **不引入新接口**：Session 和 ConfigService 都是 concrete class，不抽 abstract interface。理由：当前只有一个实现，"一个 adapter = hypothetical seam"（codebase-design 原则）
7. **PomodoroEngine 接口签名不变**：Facade 仍然 `implements PomodoroEngine`，EngineManager mixin 和 Provider 零改动

---

## 风险

- **Notification ID 获取的异步时机**：`_pomodoroNotificationId` 是 lazy async getter，Session 中首次调度通知时可能需要 await。原先 Engine 里也是 await，不影响顺序
- **ConfigService.customPomodoros 与 Session.activeCustomPomodoro 不一致**：当用户在 ConfigService 中 deletePreset 时，如果当前激活的是那个预设，需要同步清空 Session 的 `_activeCustomPomodoro`。Facade 的 `deletePomodoro` 需协调：先 configService.delete → 再 session.clearIfActive(id)
- **测试隔离**：`test createEngine()` 原先是一个构造函数，现在变成三步（Session + ConfigService + Facade）。可以在 Facade 里提供 `PomodoroEngineImpl.testFactory(...)` 工厂或直接在测试辅助函数里做。不影响现有测试断言
- **不删文件**：原 `pomodoro_engine.dart` 中删除的代码块是"移入"新文件而非物理删除（遵守用户规则），先完成迁移验证通过后再决定保留与否
