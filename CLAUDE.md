# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 约束与规范
* **使用中文输出**：与用户的所有沟通、讨论、解答、`Git commit message` 都必须使用中文。
* **工具调用规范**：
  * 调用 `EnterPlanMode` 时，必须**不传递任何参数**（特别是不要传入 `reason` 参数），否则会导致参数校验失败。
  * 调用 `TaskList` 时，必须**不传递任何参数**（特别是不要传入 `reason` 参数），否则会导致参数校验失败。
* **版本目标管理 (Version Goal)**：所有的任务均依赖 `docs/version_goal/` 下的版本规划。完成任何 Bug 修复、功能优化或新增功能时，必须在当前版本的 `summary.md` 中记录产品层面的变更（不涉及代码实现细节）。

## 常用开发命令
* 运行应用：
  * 开发环境：`flutter run -t lib/main_dev.dart`
  * 测试环境：`flutter run -t lib/main_test.dart`
  * 生产环境：`flutter run -t lib/main_prod.dart`
* 构建与检查：
  * 构建生产环境 APK：`flutter build apk -t lib/main_prod.dart --release`
  * 代码静态检查：`flutter analyze`
  * 代码格式化：`dart format .`
* 测试：
  * 运行所有测试：`flutter test`
  * 运行单个测试：`flutter test <file_path>` (例如 `flutter test test/task_service_test.dart`)
* 代码生成（数据模型与 Isar 实体）：
  * `dart run build_runner build` (可追加 `--delete-conflicting-outputs` 强制覆盖冲突文件)

## 核心架构与目录划分
* `lib/features/`：按业务领域隔离的模块（`tasks`, `habits`, `tomato`, `calendar`, `checklist`, `settings`, `operation_undo`）。各模块内部进行分层组织（`models/`, `repositories/`, `providers/`, `services/`, `pages/`, `widgets/`）。禁止跨模块直接操作数据库。
* `lib/core/`：系统级、无业务逻辑的基础设施（`config/` 三套环境隔离, `di/` GetIt 注入, `logger/` 全局日志, `router/` GoRouter 路由, `ui/` 全局提示）。
* `lib/shared/`：跨业务模块复用的 UI 小部件与通用实体基类。

## 核心设计模式
* **撤销与重做系统 (Undo/Redo System)**：通过 `OperationStackProvider` 持久化 `Operation`。使用 `EntityRegistry` (通过 `DomainOperationReverter` 委托) 和 `OperationRendererRegistry` 实现还原逻辑与渲染 UI 与业务实体的双重解耦。
* **Reminder Scheduler (Ports and Adapters)**：`TaskReminderService` 仅面向 `TaskReminderSchedulerPort` 接口编程，由 `FlutterLocalTaskReminderScheduler` 适配器具体实现本地通知。
* **领域事件总线 (Event Bus)**：全局 `EventBus` 负责解耦式的模块联动通信，模块通过发出和捕获领域事件实现解耦。
* **清单管理 (SmartList/ChecklistVO)**：通过 `ChecklistVO` 统一封装物理清单与逻辑智能清单（ID 为负数），简化 UI 和业务过滤层。

## GitHub 发布流程
1. 执行 `git commit .` 提交开发修改。
2. 确认 `@docs/version_goal/` 中最新的版本号规划。
3. 修改对应的 `new_version` 文件夹名称为最新的版本号。
4. 执行 `git commit .` 并 `git push`。
5. 运行 `flutter build apk`，将构建生成的 APK 作为 Release 资源发布到 GitHub。

## Agent skills

### Issue tracker

本仓库的问题与产品需求文档均以 GitHub 工单形式管理。外部提交的合并请求不纳入工单分类处理范围。详情参见 `docs/agents/issue-tracker.md`。

### Triage labels

使用标准工单分类标签体系：`needs-triage`、`needs-info`、`ready-for-agent`、`ready-for-human`、`wontfix`。详情参见 `docs/agents/triage-labels.md`。

### Domain docs

采用单上下文文档架构：仓库根目录的 `CONTEXT.md` 加 `docs/adr/` 架构决策目录。详情参见 `docs/agents/domain.md`。
