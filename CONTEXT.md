# Domain Context: My Dida (我的滴答)

本文档是“My Dida”项目的核心领域上下文，定义了项目的业务背景、通用语言（Glossary）、技术栈以及核心架构决策。

---

## 1. 业务背景 (Business Context)

"My Dida"（我的滴答）是一款面向个人效能管理的 Flutter 移动应用程序（类似于滴答清单/TickTick）。它旨在帮助用户管理日常待办任务、建立和维持良好习惯、通过番茄钟进行专注时间管理，并通过多维度的日历与四象限视图来规划和回顾日程。

---

## 2. 通用语言与核心实体 (Ubiquitous Language)

为了在代码、工单和讨论中保持术语一致，特定义以下核心领域词汇：

* **任务 (Task)**：用户需要完成的具体待办事项。
  * 对应实体：`lib/features/tasks/models/task.dart`
  * 属性包括：标题、描述、开始/截止时间、重复规则（基于 RRule）、优先级、关联清单 ID，以及关联的提醒计划。
* **任务变更 (Task Mutation)**：用户对任务发起的一次完整业务意图，例如完成、调整日程、移动清单或删除；同一意图引起的所有任务状态变化在业务上视为一个整体。
  * 避免使用：任务命令 (Task Command)、任务生命周期操作 (Task Lifecycle Operation)。
* **任务垃圾箱 (Task Trash)**：保存已软删除任务及其任务树的临时区域。恢复任务时恢复同一次删除涉及的任务树；原清单不存在时恢复到收集箱。
* **清单 (Checklist)**：任务的分组容器，用户可以自定义清单来归类任务（例如“工作”、“生活”）。
  * 对应实体：`lib/features/checklist/models/checklist.dart`
* **清单文件夹 (ChecklistFolder)**：用于组织多个清单的可选容器；清单可以不属于任何清单文件夹。
  * 避免使用：Folder、任务文件夹。
* **收集箱 (Inbox)**：系统唯一的默认清单，承担未明确指定清单时的任务归属；它不能被删除、重命名或移入清单文件夹。
  * 避免使用：ID 为 1 的清单、名为 Inbox 的普通清单。
* **清单视图 (Checklist View)**：物理清单呈现和组织任务的方式，目前包括列表视图与看板视图；列表视图按看板列顺序纵向展开任务，切换视图不会丢弃看板结构。智能清单不拥有清单视图或看板列，只提供列表形式的筛选结果。
* **看板列 (ChecklistColumn)**：属于某个清单的任务分组；任务可以暂时不属于任何看板列，此时处于“未分组”。
  * 避免使用：Column、任务状态。
* **未分组 (Ungrouped)**：物理清单中未归属实际看板列的顶层任务所处的虚拟分组，固定排列在实际看板列之前；它不能被重命名或删除。
* **智能清单 (SmartList) 与清单值对象 (ChecklistVO)**：智能清单用于按照特定业务逻辑动态过滤任务（如“今天”、“明天”、“最近7天”、“所有”、“已完成”、“垃圾箱”、“收集箱”）。它在底层通过负数 ID 区分，但在 UI 交互与数据层中，通过 `ChecklistVO` 值对象对物理清单与智能清单进行统一封装和表达。
  * 对应值对象：`lib/features/checklist/models/checklist_vo.dart`
* **检查点 (CheckPoint)**：任务正文中的轻量完成项，依附于单个任务，不具有独立排期或清单归属。
  * 对应实体：`lib/features/tasks/models/check_point.dart`
  * 避免使用：子任务。
* **子任务 (Subtask)**：通过父任务关系组织的独立任务；它拥有自己的任务身份，并只在同一父任务的直接子任务之间排序。
  * 避免使用：检查点。
* **任务时间 (TaskTime)**：任务排期中全部时间信息的唯一事实来源，分为全天、浮动时间和固定时间三种互斥模式；开始时间、截止时间与全天属性不具有独立于任务时间的可变语义。固定时间代表真实时间点，跨时区后当地钟表时间随之变化；浮动时间保留当地钟表时间；全天时间保留日历日期且不参与时区换算。它与记录真实事件的创建时间、完成时间相区别。
  * 用户输入的当地时刻若因夏令时跳变而不存在，则拒绝该时间；若该时刻出现两次，则必须明确选择对应的 UTC 偏移。自动生成重复发生时间时，不存在的时刻顺延穿过跳变缺口，重复时刻选择第一次发生。
* **任务排期 (Task Schedule)**：任务可以无排期、只有截止时间，或具有完整时间段；只有开始时间属于非法状态。仅有截止时间的任务统一称为“截止时间任务”，不使用“时间点任务”。任务排期的时间、重复规则与提醒计划作为一次完整任务变更共同校验和生效，不存在对外可见的局部中间状态。
  * 任务排期同时约束提醒计划是否合法以及提醒以哪个任务时间为基准，但不包含通知向操作系统的实际注册、取消或投递。
  * 清除任务排期同时清除重复规则与提醒计划；无排期任务不保留重复锚点或提醒基准。
* **重复任务 (Recurring Task)**：带有重复规则的任务；未来各次发生在日历中只是同一任务排期的投影，不具有独立任务身份。当前任务完成后，下一次发生才成为新的独立任务，并拥有自己的完成状态与检查点状态。
  * 每天、每周、每月和每年的日历型重复保持当地钟表时间；每分钟和每小时的时长型重复保持真实经过时长。
  * 时间段任务按日历型规则重复时，开始与结束分别保持当地钟表时间；按时长型规则重复时，整体保持真实经过时长及原有实际持续时长。
* **习惯 (Habit)**：用户期望长期培养的行为（如“早起”、“背单词”）。
  * 对应实体：`lib/features/habits/models/habit.dart`
  * 支持三种打卡类型（`HabitType`：是/否打卡、次数打卡、时间打卡），并关联了单次目标值（targetValue）与当前值（currentValue）。具有独立的提醒时间，并记录当前累计打卡次数（currentCheckInCount）、总打卡次数与历史最长连续打卡天数。
* **打卡记录 (HabitCheckInRecord)**：每次习惯打卡所产生的历史记录，包含打卡的时间戳。
  * 对应实体：`lib/features/habits/models/habit_check_in_record.dart`
* **番茄记录 (TomatoRecord)**：用户使用番茄钟进行专注的历史记录，包括专注的时长、开始时间、是否完成以及关联的任务。
  * 对应实体：`lib/features/tomato/models/tomato_record.dart`
* **自定义番茄 (CustomTomato)**：用户配置的个性化番茄钟模板，包含自定义名称与专注时间。
  * 对应实体：`lib/features/tomato/models/custom_tomato.dart`
* **提醒计划 (TaskReminderPlan)**：依附于任务排期、定义当前真实任务在何时提醒用户的配置；其合法性与计算基准由任务排期决定，不直接作用于尚未获得独立任务身份的未来重复投影。通知的实际注册、取消和投递不属于提醒计划。
  * 提醒计划与任务排期可以在通知注册失败时继续保存；通知权限、系统限制或投递异常不改变任务排期本身，只影响提醒能否实际送达。
  * 对应 VO：`lib/features/tasks/models/task_reminder_plan.dart`

---

## 3. 技术栈 (Technical Stack)

* **UI 开发框架**：Flutter
* **本地数据库**：Isar 数据库 (`isar_community`) - 强类型、支持嵌入对象、ACID 事务，通过 `build_runner` 生成结构代码。
* **状态管理**：Provider 状态管理库 - 使用 `MultiProvider` 集中注册，使用 `ChangeNotifierProxyProvider` 处理不同状态之间的依赖联动。
* **依赖注入**：GetIt (`locator.dart`) - 用于管理仓储层和服务层单例的初始化与获取。
* **路由管理**：GoRouter - 提供声明式路由，支持参数化页面导航。
* **本地通知服务**：`flutter_local_notifications` - 实现定时提醒与即时通知。

---

## 4. 架构设计与核心模式

### 4.1 核心目录划分与职责
* `lib/features/`：细粒度的、按业务领域隔离的功能模块（包括 `tasks`、`habits`、`tomato`、`calendar`、`checklist`、`settings`、`operation_undo`）。每个模块内部采用分层组织：
  - `models/`：领域数据模型，包含 Isar 实体与值对象（VO）。
  - `repositories/`：数据访问层，封装了针对对应数据表的增删改查。
  - `providers/`：状态管理层，作为 UI 视图层与底层 Service/Repository 之间的桥梁。
  - `services/`：核心业务逻辑服务（如通知发送、重复任务投影等）。
  - `pages/`：路由绑定的完整视图层页面（如 `TaskPage`、`HabitsPage`、`TomatoPage` 等）。
  - `widgets/`：模块内部复用的 UI 组件（如卡片组件与交互弹窗等）。
* `lib/core/`：系统级、无业务逻辑基础设施：
  - `config/`：全局应用环境隔离配置（开发、测试、生产环境）。
  - `di/`：依赖注入（GetIt）定位器配置。
  - `logger/`：全局日志工具。
  - `router/`：基于 `go_router` 的核心路由表。
  - `ui/`：全局提示等 UI 交互辅助服务。
* `lib/shared/`：跨业务模块复用的公共 UI 小部件（如公共选择组件、自定义日期选择器）和实体基类。

### 4.2 提醒服务的端口与适配器模式 (Ports and Adapters)
`TaskReminderService`（业务逻辑）不直接依赖具体的本地通知组件，而是面向 `TaskReminderSchedulerPort` 接口（端口）进行编程。具体的提醒发送行为由 `FlutterLocalTaskReminderScheduler`（适配器）来实现，该设计极大地提高了业务逻辑的可测试性，并隔离了平台底层插件。

### 4.3 领域事件总线模式 (Event Bus)
系统设计了全局的 `EventBus` 总线实现解耦式的模块联动通信。当某个业务模块发生关键状态变更时（例如关联番茄钟的完成状态、清单的删除与恢复等），模块不会同步调用其他业务模块的逻辑，而是异步发出领域事件（例如 `ChecklistDeletedEvent`），由对应的领域协同监听器（如 `TaskEventListener`）进行统一捕获并做出相应的状态调整。这确保了核心模块之间具有极高的自闭合度。

---

## 5. 架构决策记录 (ADRs)
有关详细的底层技术方案与决策动机，请参阅架构决策记录目录：
* [ADR-0001: 使用 Isar 数据库进行本地结构化存储](docs/adr/0001-use-isar-database-for-local-storage.md)
* [ADR-0002: 使用 Provider 进行应用级与页面级状态管理](docs/adr/0002-state-management-via-provider.md)
* [ADR-0003（已废弃）: 采用基于命令模式的操作栈实现撤销重做系统](docs/adr/0003-command-pattern-for-undoredo-operation-stack.md)
* [ADR-0004: 通过调度器端口解耦任务定时提醒与底层通知服务](docs/adr/0004-decoupled-reminders-via-scheduler-port.md)
