# AGENTS.md

本文件定义 Agent 在本仓库中的现行工作规则。项目为个人自用 Flutter 应用，优先改善功能、外观与日常操作体验，不为商店发布、正式签名或公开文档投入额外工作。

## 沟通

- 与用户的沟通、讨论、解答和 Git commit message 使用中文。

## 事实来源

- **当前实现**：以源码和测试为准。文档与实现冲突时，先按实现判断现状，再修正文档或向用户指出冲突。
- **当前版本目标**：以 `docs/version_goal/new_version/goal.md` 为准。它描述计划达到的状态，不代表功能已经实现。
- **已完成变化**：记录在 `docs/version_goal/new_version/summary.md`，只写用户可感知的 Bug 修复、优化和新增功能，不写实现细节。
- **历史资料**：`docs/version_goal/` 下除 `new_version` 外的版本目录仅供追溯，不代表当前实现或当前目标。

开始开发前，确认任务已纳入 `goal.md`。GitHub Issue 与无需长期跟踪的直接任务都可以纳入当前版本；未纳入时先与用户确认并更新目标。完成需求、Bug 修复或功能优化后，更新 `summary.md`；有关 Issue 的任务还应更新或关闭对应 Issue。

## 常用命令

- 开发环境：`flutter run -t lib/main_dev.dart`
- 测试环境：`flutter run -t lib/main_test.dart`
- 生产环境：`flutter run -t lib/main_prod.dart`
- 构建生产 APK：`flutter build apk -t lib/main_prod.dart --release`
- 静态检查：`flutter analyze`
- 格式化：`dart format .`
- 全部测试：`flutter test`
- 单个测试：`flutter test <file_path>`
- 生成模型代码：`dart run build_runner build --delete-conflicting-outputs`

## 代码边界

- `lib/features/` 按业务能力组织，现有模块包括 `tasks`、`habits`、`pomodoro`、`calendar`、`checklist`、`settings` 和 `data_transfer`。
- `lib/core/` 放置环境配置、依赖注入、路由、日志、主题、校验、事件与全局 UI 基础设施。
- `lib/shared/` 放置跨业务复用的 UI、实体基类和仓储基类。
- 业务模块可以依赖其他模块公开的模型、服务或端口；跨领域数据写入应通过所属模块的服务、仓储、端口或明确的协调层完成。
- 通用操作历史页面和全局撤销栈不属于现行架构。具体业务能力可以提供受 revision 约束的即时撤销。

Provider 在 `lib/main.dart` 组合，GetIt 依赖在 `lib/core/di/locator.dart` 注册，Isar 实体 Schema 也以该初始化代码和各模型声明为准。路由配置位于 `lib/core/router/go_router.dart`。

## 按需读取的文档

- 处理 GitHub Issue、需求状态或 Triage 时，读取 `docs/agents/issue-tracker.md` 和 `docs/agents/triage-labels.md`。
- 修改领域术语或架构决策时，读取 `CONTEXT.md`、相关 `docs/adr/` 以及 `docs/agents/domain.md`。
- 修改 Isar 实体、索引、迁移或数据兼容逻辑时，读取 `docs/database_schema.md`。
