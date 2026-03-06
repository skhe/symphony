# 基于 Symphony 构建自动化软件开发工作流（端到端）

## 1. 目标与范围

本文定义一条可落地的自动化交付链路，覆盖从需求输入到 feature/bugfix 发布与回归复盘的全流程，适配：

- 需求分析与任务拆解
- 技术方案设计与风险评审
- 仓库环境准备与分支策略
- 自动化开发执行（编码、测试、评审）
- 发布、回滚、度量与持续优化

## 2. 工作流总览（Symphony + Linear + GitHub）

```text
需求输入 -> Linear Todo
  -> (自动) In Progress + Codex Workpad 初始化
  -> 复现/基线采集 + pull 同步
  -> 方案设计/实现/验证
  -> 提交+推送+PR 反馈闭环
  -> Human Review
  -> Merging -> Done
  -> 发布验证/回滚预案/指标回收
```

核心原则：

- 单一事实源：每个 issue 只维护一个 `## Codex Workpad` 评论。
- 状态驱动执行：按 Linear 状态路由自动动作，不跳步。
- 证据先行：所有关键决策必须在 workpad 记录输入/输出证据。
- 门禁前移：在 push 前完成针对性验证，避免无效 PR 循环。

## 3. 分阶段流程设计

### 3.1 需求分析阶段

输入：业务描述、问题现象、约束条件。  
输出：可执行 issue（目标、边界、验收标准、验证要求）。

自动化动作：

- 标准化 issue 模板：`背景 / 目标 / 非目标 / Acceptance Criteria / Validation`。
- 缺失字段检测：若未提供验收或验证项，自动补充默认模板并标记风险。
- 语义拆分建议：将大任务拆为可并行子任务（同项目 Backlog）。

门禁：

- 必须有可验证的 Acceptance Criteria。
- 必须有最小可执行 Validation 命令或手工步骤。

### 3.2 技术方案设计阶段

输入：已结构化需求。  
输出：方案摘要（架构、改动点、风险、回滚策略、测试策略）。

自动化动作：

- Codex 先输出“分层计划 + principal-style 自审”并写入 workpad。
- 对高风险改动（数据迁移、协议变更）自动要求附加回滚路径。
- 发现超范围优化时，自动新建 Backlog issue，并与当前 issue 建立 `related`/`blockedBy` 关系。

门禁：

- 方案必须明确输入/输出与失败处理。
- 必须列出不做项（Non-goals），防止 scope creep。

### 3.3 仓库环境搭建阶段

输入：方案与目标仓库。  
输出：可开发分支、同步基线、可复现本地环境。

自动化动作：

- 执行 `pull` 规范：`fetch` + 当前分支 fast-forward + merge `origin/main`。
- 记录 `pull skill evidence`：merge source、结果（clean/conflicts resolved）、HEAD 短 SHA。
- 初始化分支命名规范：`<ticket>-<topic>`。

门禁：

- 禁止在未同步基线时开始代码修改。
- 冲突必须记录解决意图与验证结果。

### 3.4 新需求/问题提出阶段（增量管理）

输入：执行过程中发现的新问题或优化点。  
输出：独立 issue（Backlog）与清晰依赖关系。

自动化动作：

- 自动判定是否超出当前 ticket 范围。
- 若超范围：创建新 issue，附标题、描述、验收标准、项目归属、关联关系。
- 当前 ticket workpad 中仅记录引用，不扩展实现范围。

门禁：

- 当前 issue 不允许 silently scope increase。

### 3.5 Feature/Bugfix 开发与发布阶段

输入：分支与实施计划。  
输出：提交、PR、验证证据、可发布变更。

自动化动作：

- 编码中持续更新 workpad：计划勾选、新增任务、风险备注。
- push 前强制运行 Validation/Test Plan；失败则阻断 push。
- 自动执行 PR feedback sweep：
  - 顶层评论
  - inline review comments
  - review summaries/states
- 每条可执行反馈必须“代码修复或明确反驳并回复”。

门禁：

- 进入 `Human Review` 前必须满足：
  - 验收项全通过
  - 验证全通过
  - 无未处理可执行评论
  - PR checks 全绿

### 3.6 发布、回滚与复盘阶段

输入：已通过评审的 PR。  
输出：合并完成、发布确认、回滚预案可执行、指标归档。

自动化动作：

- `Merging` 状态使用 `land` 流程循环直到合并完成。
- 发布后验证关键路径（核心业务流 + 错误监控 + 性能基线）。
- 失败时按预案快速回滚并记录根因。

门禁：

- 无运行时验证证据不得标记 `Done`。
- 回滚步骤必须可脚本化或命令化复用。

## 4. Linear 状态机与自动化动作映射

| Linear 状态 | 自动动作 | 退出条件 |
| --- | --- | --- |
| Backlog | 不执行实现，仅等待排期 | 人工转 Todo |
| Todo | 立即切 In Progress，创建/复用 workpad | workpad 初始化完成 |
| In Progress | 执行计划、实现、验证、更新 PR | 完成所有门禁 |
| Human Review | 只轮询反馈，不做无授权改动 | 审批通过或被打回 |
| Rework | 重置方案并重新实施（必要时重建分支/PR） | 重新满足门禁 |
| Merging | 执行 land 流程直至合并 | PR merged |
| Done | 终态，不再修改 | - |

## 5. 标准工作台（Workpad）字段约定

每个 issue 维持单条 `## Codex Workpad` 评论：

- 环境戳：`<host>:<abs-workdir>@<short-sha>`
- `Plan`：层级 TODO + 勾选
- `Acceptance Criteria`：必须可验证
- `Validation`：命令级证据
- `Notes`：按时间追加关键里程碑
- `Confusions`：仅记录真实歧义点

建议追加字段（可选）：

- `Risks`：高风险变更与缓解策略
- `Decision Log`：关键方案取舍

## 6. 推荐命令与流水线门禁

### 6.1 本地执行基线

```bash
git config rerere.enabled true
git config rerere.autoupdate true
git fetch origin
git pull --ff-only origin "$(git branch --show-current)"
git -c merge.conflictstyle=zdiff3 merge origin/main
```

### 6.2 交付门禁清单

- 必须存在复现信号（变更前）与验证信号（变更后）。
- 必须在最新基线上完成验证。
- 必须完成 PR feedback sweep。
- 必须在 Linear 中维护实时 workpad 勾选状态。

## 7. 指标体系（用于持续优化）

建议至少采集以下指标：

- 需求到首个可验证提交的 Lead Time
- PR 评论到关闭的平均响应时长
- 单 ticket 返工次数（Rework count）
- 合并后 24/72 小时回滚率
- 验证失败分布（测试、环境、流程）

基于指标进行流程调优：

- 若 Rework 高：强化需求模板与方案评审门禁。
- 若 PR 周期长：增加自动化反馈归并与优先级标注。
- 若回滚率高：提升发布前运行时验证覆盖。

## 8. 失败处理与应急回退

常见失败及处理：

- 工具缺失（如 `gh` 不可用）：启用 API 或本地 git 备用路径，并记录偏差。
- 权限/鉴权缺失：判定为真实 blocker，写入 workpad blocker brief。
- 校验失败：禁止推进状态，先修复再复验。

应急原则：

- 优先保证可回退与可解释。
- 不以“先合并后修复”替代验证门禁。

## 9. 落地建议（最小可行版本）

1. 先在团队内统一 issue 模板和 workpad 模板。
2. 将 `pull / commit / push / land / linear` 作为标准 skill 组合。
3. 配置 CI 对应 `Validation` 字段中的关键命令。
4. 每周复盘一次指标并更新门禁策略。

该流程可在不改变主开发习惯的前提下，把“人驱动”改为“状态机 + 证据驱动”，显著降低遗漏步骤、返工和发布风险。
