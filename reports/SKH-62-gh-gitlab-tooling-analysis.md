# SKH-62 技术调研报告：`gh` 与 GitLab 自部署 CLI 方案

- Issue: `SKH-62`
- 调研日期: 2026-03-06
- 调研目标: 分析 GitHub `gh` 解决的问题，并评估 GitLab 开源自部署是否存在可替代方案，用于集成 Symphony 项目工作流。

## 1. `gh`（GitHub CLI）实际解决了什么问题

`gh` 的核心价值不是“把网页功能搬到命令行”，而是把开发者在 **代码上下文内** 高频进行的协作动作标准化、可脚本化，减少上下文切换。

从官方手册可以归纳为 5 类问题：

1. 协作对象创建与流转自动化
- 可直接创建/编辑 PR 与 Issue（`gh pr create`, `gh issue create`），并在创建 PR 时直接设 reviewer、label、project、milestone。
- 这减少了“提交代码后再去网页补元数据”的重复操作。

2. CI/CD 闭环在终端完成
- 可触发 workflow（`gh workflow run`）并持续观察执行状态（`gh run watch`）。
- 典型场景是“推送后立即观察 pipeline 是否绿”，无需切浏览器。

3. API 访问门槛降低
- `gh api` 直接封装认证请求；同一命令支持 REST（v3）与 GraphQL（v4）。
- 对自动化脚本非常关键：不必额外处理 token/header/baseline URL 逻辑。

4. 多实例/企业环境可配置
- `GH_HOST`、`GH_ENTERPRISE_TOKEN` 等环境变量支持 GitHub Enterprise Server 目标主机与凭据切换。
- 对企业内多租户、多实例场景（公网 + 内网）适配度高。

5. 扩展生态
- `gh extension` 机制允许通过 `gh-<name>` 仓库扩展命令集，且与核心命令命名空间隔离。
- 这使组织可基于 `gh` 构建内部“工作流命令层”（例如发布门禁、变更合规检查）。

## 2. GitLab 自部署是否有“类似 gh”的工具

结论：**有，官方主线是 `glab`；同时存在社区方案用于特定自动化深度。**

### 2.1 官方方案：`glab`（GitLab CLI）

GitLab 文档明确给出：`glab` 适用于 GitLab.com、GitLab Dedicated、GitLab Self-Managed，并支持多实例认证和从 git remote 自动推断 hostname。

与 `gh` 的对位能力：
- 协作对象：`glab issue`、`glab mr`。
- API 自动化：`glab api`。
- CI/CD：`glab ci`、`glab pipeline`、`glab release`、`glab variable` 等命令族。
- 自部署支持：`GITLAB_HOST`/`GL_HOST`、`GITLAB_TOKEN` 环境变量。
- 扩展能力：无与 `gh extension` 对位的原生插件系统；`glab mcp` 属于特定集成功能，而非通用扩展框架。

判断：若目标是“把 GitLab 提交/MR 流程接入 Symphony 编排”，`glab` 已具备一线 CLI 能力，且官方维护路径清晰。

### 2.2 社区与补充方案

1. `python-gitlab`（社区成熟 API 客户端 + CLI）
- 官方文档说明其提供 `gitlab` CLI，可用于本地快速命令、CI 内 API 交互、复杂脚本集成。
- 优势：更适合复杂脚本编排、对象模型操作、批处理；覆盖深度通常高于“面向人机交互”的 CLI。
- 风险：并非 GitLab 官方支持产品，需自行管理版本兼容。

2. `lab`（社区 GitLab CLI）
- README 指向其可操作 MR/Issue/milestone/snippet/CI pipeline，并支持自托管 host/token 配置。
- README 同时直接给出与 `glab` 的定位区分（`lab` 偏“less opinionated”，`glab` 偏“workflow simplification”）。
- 风险：生态与官方协同弱于 `glab`，不建议作为主路径。

## 3. `gh` vs GitLab 工具链能力对照（面向 Symphony 集成）

| 维度 | GitHub (`gh`) | GitLab 自部署推荐路径 |
|---|---|---|
| 官方 CLI 主线 | `gh` | `glab` |
| 自部署实例支持 | 通过 `GH_HOST`/Enterprise token | 文档明确支持 Self-Managed + 多实例 |
| MR/PR/Issue 终端操作 | 完整（`gh pr`, `gh issue`） | 完整（`glab mr`, `glab issue`） |
| CI/CD 终端联动 | `gh workflow run`, `gh run watch` | `glab ci`/pipeline/release 等命令族 |
| API 自动化入口 | `gh api`（REST + GraphQL） | `glab api`（可作为 REST 自动化入口） |
| 可扩展机制 | `gh extension`（原生命令插件框架） | 无原生插件系统；主要通过封装 `glab` 或利用 API 库（如 `python-gitlab`）进行脚本化扩展 |
| 复杂批处理/SDK 化 | 需外接脚本/SDK | 可组合 `python-gitlab` 强化复杂自动化 |

## 4. Symphony 工作流集成建议

### 4.1 推荐架构（分层）

1. 人机交互层（开发者侧）
- 统一 CLI 入口：GitHub 用 `gh`，GitLab 自部署用 `glab`。
- 目标：保持开发者体验一致（创建 MR/Issue、查看 pipeline、补充元数据）。

2. 编排自动化层（Agent/CI 侧）
- 轻量操作优先走 `glab api`（或 `gh api` 对位）。
- 复杂对象编排、跨项目批处理、报表聚合优先走 `python-gitlab`。

3. 凭据与实例发现层
- 明确规范环境变量注入：
  - GitHub: `GH_HOST`, `GH_TOKEN`/`GH_ENTERPRISE_TOKEN`
  - GitLab: `GITLAB_HOST`/`GL_HOST`, `GITLAB_TOKEN`
- 在 Symphony runner 中按项目/环境注入，避免硬编码。

### 4.2 最小落地路线（建议）

1. P0：CLI 对齐
- 制定 `gh`/`glab` 对照命令映射（MR/PR、Issue、CI、Release、变量管理）。
- 在项目模板中加入统一脚本入口（例如 `make mr-create`, `make ci-watch`），脚本内部根据远端类型调用 `gh` 或 `glab`。

2. P1：自动化接口稳定化
- 封装一层 `scm adapter`（GitHub/GitLab）并统一输出 JSON 结构。
- 将 `glab api` 与 `gh api` 输出标准化，降低上层编排差异。

3. P2：深度集成
- 当出现批量治理、组织级报表或复杂审批流时，引入 `python-gitlab` 做 GitLab 侧深度操作。

## 5. 风险与约束

- API 覆盖差异风险：`gh` 已明确含 GraphQL 路径；GitLab 侧若仅依赖 `glab` 可能在复杂对象关系场景需要补充 SDK。
- 认证/权限风险：
  - 访问令牌（Access Tokens）：与 GitHub `gh` 命令需要特定 token scope 类似，`glab` 使用的 GitLab 访问令牌（Personal、Project、Group Access Token）也应遵循最小权限原则，仅授予任务所必需的 `scopes`。
  - CI 作业令牌（CI Job Tokens）：GitLab CI job token 同样存在权限边界，其访问能力需要在 Symphony 凭据策略中前置建模并限制。
- 版本漂移风险：`glab`、`python-gitlab`、`lab` 更新频率不同，需在 runner 镜像中固定版本并定期回归。

## 6. 结论

- `gh` 解决的是“开发协作动作的终端化 + 自动化 + 企业实例适配 + 扩展化”四合一问题。
- GitLab 自部署存在可行且成熟的同类路径，首选官方 `glab`。
- 对 Symphony 来说，建议采用“`glab`（交互/轻自动化）+ `python-gitlab`（复杂自动化）”双层方案，既对齐 `gh` 体验，又保留深度编排能力。

## 7. 参考资料（官方/一手）

1. GitHub CLI Manual: https://cli.github.com/manual/
2. `gh pr create`: https://cli.github.com/manual/gh_pr_create
3. `gh issue create`: https://cli.github.com/manual/gh_issue_create
4. `gh api`: https://cli.github.com/manual/gh_api
5. `gh workflow run`: https://cli.github.com/manual/gh_workflow_run
6. `gh run watch`: https://cli.github.com/manual/gh_run_watch
7. `gh` environment variables (`GH_HOST`, enterprise token): https://cli.github.com/manual/gh_help_environment
8. `gh extension`: https://cli.github.com/manual/gh_extension
9. GitLab CLI docs (`glab`, Self-Managed, env vars, command list): https://docs.gitlab.com/cli/
10. GitLab REST API third-party clients: https://docs.gitlab.com/api/rest/third_party_clients/
11. python-gitlab CLI usage: https://python-gitlab.readthedocs.io/en/stable/cli-usage.html
12. lab repository: https://github.com/zaquestion/lab
