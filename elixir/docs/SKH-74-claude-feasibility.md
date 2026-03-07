# SKH-74: Symphony 具体任务执行是否可用 Claude（代码级分析）

## 结论摘要

- 结论：`有条件可用`，不是开箱即用替换。
- 当前 Symphony Elixir 执行面是 `Codex app-server` 协议绑定，而不是“任意 LLM 后端”抽象。
- 若 Claude 侧能提供与当前 `initialize -> thread/start -> turn/start` 兼容的 app-server 协议，则多数任务可复用现有编排能力。
- 若 Claude 仅提供非兼容接口（例如仅聊天 API/CLI），则需要先实现协议适配层或重构 provider 抽象后才可用于具体任务执行。

## 代码证据（当前实现）

1. 启动命令虽可配置，但默认与命名均为 Codex：
   - `elixir/lib/symphony_elixir/config.ex`：`@default_codex_command "codex app-server"`
   - `elixir/lib/symphony_elixir/codex/app_server.ex`：通过 `bash -lc <codex.command>` 启动会话进程
2. 会话协议固定为 Codex app-server 握手与 turn 流程：
   - `elixir/lib/symphony_elixir/codex/app_server.ex`：发送 `initialize`、`thread/start`、`turn/start`
   - `SPEC.md` 10.2/17.5：同样约束该协议流程
3. 运行时状态与观测字段以 Codex 事件/语义命名：
   - `elixir/lib/symphony_elixir/orchestrator.ex`：`{:codex_worker_update, ...}`
   - `elixir/lib/symphony_elixir/status_dashboard.ex`：大量 `codex_*` 指标与事件人类化逻辑
4. 动态工具并非 Claude/Codex 专属，但挂载机制仍依赖当前 app-server 协议：
   - `elixir/lib/symphony_elixir/codex/dynamic_tool.ex`：目前提供 `linear_graphql`

## 任务维度可用性矩阵

| 任务类型 | 是否可用 Claude | 条件 | 说明 |
|---|---|---|---|
| 仓库内代码修改与命令执行 | 可用（条件） | Claude 端需兼容当前 app-server 协议 | 编排层可继续调度，关键在会话协议兼容 |
| Linear 工单读写（`linear_graphql`） | 可用（条件） | Claude 端需能触发同一动态工具调用机制 | 工具本身在 Symphony 侧实现，与模型弱耦合 |
| 多轮 continuation（同 issue 多 turn） | 可用（条件） | 需支持 thread/turn 语义并稳定返回 ID | `AgentRunner` 依赖 thread/turn 生命周期 |
| 审批/沙箱策略透传 | 可用（条件） | 需支持等价 `approvalPolicy/sandbox` 语义 | 当前配置键为 `codex.*`，语义可映射但命名偏 Codex |
| 事件观测与 token 指标 | 部分可用 | 需提供等价 usage/rate-limit 事件 | 否则 dashboard 需新增映射或降级处理 |
| 无适配直接替换为 Claude 非兼容 API | 不可用 | 无 | 现有实现没有 provider 抽象层，协议不兼容会直接失败 |

## 风险与限制

- 协议风险：当前实现直接解析 Codex app-server 事件形态，接口差异会导致 turn 流程中断。
- 观测风险：`codex_*` 指标与事件文案若无映射，会出现统计缺失或误导。
- 配置语义风险：配置键与校验围绕 `codex.*`，多 provider 时可读性与可维护性下降。
- 测试覆盖风险：现有测试主要覆盖 Codex 路径；迁移到 Claude 需要新增 provider 兼容测试集。

## 可落地路径（按改动规模）

### 路径 A：最小改动（推荐起步）

- 保持现有 Orchestrator/AgentRunner 不变。
- 增加 Claude->Codex app-server 协议适配器（外部进程），让 `codex.command` 指向该适配器。
- 优点：改动集中、风险相对可控。
- 代价：新增一层适配维护成本，排障链路更长。

### 路径 B：中等改动（长期更稳）

- 在 Symphony 内抽象 `ProviderSession`（启动、turn、事件、工具调用能力）。
- 把 `SymphonyElixir.Codex.AppServer` 下沉为一个 provider 实现，再新增 Claude provider。
- 优点：架构清晰，便于多模型扩展。
- 代价：重构范围大，需要补齐回归测试。

## 建议

- 短期：按路径 A 先验证“任务执行可行性”，快速拿到真实运行数据。
- 中期：若 Claude 执行占比提升，推进路径 B，消除当前 Codex 命名与协议耦合。
- 验收口径（本议题）：
  - 明确“可用”的前提是协议兼容或适配器存在；
  - 明确“不可用”的边界是无适配直接接入非兼容 API；
  - 明确后续工程化成本集中在协议与观测层。
