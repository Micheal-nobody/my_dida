# Issue tracker: GitHub

GitHub Issues 管理需要跟踪的需求、Bug、讨论和执行状态。`docs/version_goal/new_version/goal.md` 决定哪些 Issue 或直接任务属于当前版本；历史版本目录不作为当前 Issue 状态来源。

个人自用的小型直接任务不强制创建 Issue，但开始开发前必须纳入当前版本目标。需要长期跟踪、讨论、延期或拆分的工作应创建 Issue。涉及 Issue 的工作完成后，更新或关闭 Issue，并把用户可感知的结果写入 `summary.md`。

## Conventions

- **Create an issue**: `gh issue create --title "..." --body-file <file>`。多行正文优先通过临时 Markdown 文件传入，以兼容当前 PowerShell 环境。
- **Read an issue**: `gh issue view <number> --comments`, filtering comments by `jq` and also fetching labels.
- **List issues**: `gh issue list --state open --json number,title,body,labels,comments --jq '[.[] | {number, title, body, labels: [.labels[].name], comments: [.comments[].body]}]'` with appropriate `--label` and `--state` filters.
- **Comment on an issue**: `gh issue comment <number> --body "..."`
- **Apply / remove labels**: `gh issue edit <number> --add-label "..."` / `--remove-label "..."`
- **Close**: `gh issue close <number> --comment "..."`

Infer the repo from `git remote -v` — `gh` does this automatically when run inside a clone.

## Pull requests as a triage surface

**PRs as a request surface: no.**

When set to `yes`, PRs run through the same labels and states as issues, using the `gh pr` equivalents:

- **Read a PR**: `gh pr view <number> --comments` and `gh pr diff <number>`.
- **List external PRs for triage**: use `gh pr list`, retaining external contributors only.
- **Comment / label / close**: use `gh pr comment`, `gh pr edit`, and `gh pr close`.

GitHub shares one number space across issues and PRs, so a bare `#42` may be either — resolve with `gh pr view 42` and fall back to `gh issue view 42`.

## When a skill says "publish to the issue tracker"

Create a GitHub issue.

## When a skill says "fetch the relevant ticket"

Run `gh issue view <number> --comments`.

## Wayfinding operations

Used by `/wayfinder`. The map is one issue with child issues as tickets.

- Label maps with `wayfinder:map`.
- Link tickets through GitHub sub-issues, falling back to a task list when unavailable.
- Use `wayfinder:<type>` labels for `research`, `prototype`, `grilling`, and `task`.
- Represent blocking with native issue dependencies, falling back to a `Blocked by:` line.
- Claim work using `gh issue edit <number> --add-assignee @me`.
- Resolve by commenting with the answer, closing the ticket, and updating the map.
