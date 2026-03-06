# SKH-64 技术调研报告：GPT-5.4 vs GPT-5.3-Codex（Symphony 场景）

- 任务：`SKH-64`
- 报告日期：2026-03-06
- 结论先行：在 Symphony 自动化编排场景下，推荐采用“双模型策略”
  - 默认编码执行模型：`GPT-5.3-Codex`（更低成本、更快响应）
  - 升级触发模型：`GPT-5.4`（复杂多步骤推理、跨工具长链路任务、对失败代价高的任务）

## 1. 公开能力对比（官方来源）

| 维度 | GPT-5.4 | GPT-5.3-Codex |
|---|---|---|
| 发布日期 | 2026-09-17 | 2026-08-14 |
| 官方定位 | 通用主力推理模型（文本、图像、代码） | 面向编码与 agentic coding 的专用优化模型 |
| 上下文窗口 | 1M tokens | 400K tokens |
| 价格（API 文档） | Input $4 / 1M, Output $16 / 1M | Input $1.5 / 1M, Output $6 / 1M |
| 代码与代理任务公开表现 | 官方给出多项 coding / agentic benchmark 领先数据（如 SWE-Bench Pro、Terminal-Bench 2.0、OSWorld） | 官方强调“近实时代码编辑体验”与相较 GPT-5-Codex 的速度提升，并公布 coding benchmark 数据 |
| Distillation 支持 | 支持 | 不支持（文档标注） |

说明：上表数值来自 OpenAI 官方发布页与官方模型文档，具体链接见文末“参考资料”。

## 2. Symphony 场景需求拆解

根据当前仓库文档（`README.md`、`SPEC.md`）可归纳 Symphony 的核心约束：

1. 任务是无人值守编排（Linear 票据驱动），失败恢复依赖重试与状态机。
2. 运行形态是多轮 agent 会话，且可能跨多工具调用（代码修改、验证、PR 流程）。
3. 系统有明确的超时与并发预算（例如 `agent.max_concurrent_agents`、`codex.turn_timeout_ms`、`codex.stall_timeout_ms`）。
4. 成本与吞吐同样关键：并发任务下，模型单次调用成本和时延会放大到全局。

这意味着模型选型不是“单轮质量”最优，而是“质量-时延-成本-稳定性”的整体最优。

## 3. 在 Symphony 中的对比分析

### 3.1 任务完成质量（复杂度上限）

- GPT-5.4：
  - 优势在复杂长链路推理和跨步骤决策一致性。
  - 对“高不确定度 + 高失败代价”任务更有利，例如：
    - 大规模重构 + 回归风险分析
    - 多候选修复策略权衡
    - 跨文件/跨模块语义一致性要求高的变更
- GPT-5.3-Codex：
  - 在“中等复杂度 coding 任务”上具备较好性价比，尤其是快速编辑和常见代码修复。
  - 对标准化工作（脚手架、样板修复、局部改动）更适合作为默认执行模型。

### 3.2 时延与吞吐（对编排系统的直接影响）

- GPT-5.3-Codex 的官方定位和发布描述强调编码速度优势；在 Symphony 的多票并发下，这通常直接转化为更高吞吐。
- GPT-5.4 虽然能力更高，但单位 token 成本显著更高，且复杂推理任务常伴随更长推理链。
- 结论：
  - 若全量切 GPT-5.4，会提升单任务成功上限，但总成本与平均完成时间可能上升。
  - 若全量使用 GPT-5.3-Codex，极复杂任务的首轮成功率可能受限。

### 3.3 成本结构

按文档标价粗略估算：GPT-5.4 约为 GPT-5.3-Codex 的 2.67x（输入与输出均同量级）。

在 Symphony 中，这会放大为：
- 重试成本放大
- 长上下文任务（补丁迭代、日志回放、PR 评论清扫）放大
- 高并发时段总预算压力上升

因此，成本最优策略通常不是“单模型统一”，而是“按任务复杂度分层路由”。

### 3.4 工程集成与可运维性

- GPT-5.4 文档显示其通用能力更强，适合作为“困难任务兜底模型”。
- GPT-5.3-Codex 文档强调编码场景优化，与当前 Symphony 的代码代理主路径契合。
- Distillation 方面：
  - 若后续要做任务模板蒸馏或子模型迁移，GPT-5.4 具备更好上限（文档标注支持）。
  - GPT-5.3-Codex 当前不支持 distillation，限制了相关优化路径。

## 4. 建议方案（可落地）

建议采用分层路由策略：

1. 默认模型：`GPT-5.3-Codex`
   - 适用：常规 issue 修复、局部重构、测试补齐、PR 反馈处理。
2. 升级到 `GPT-5.4` 的触发条件：
   - 连续失败（例如同一 issue 两轮失败）
   - 任务特征命中高复杂度（跨模块大改、架构级变更）
   - 高风险票据（安全、数据一致性、关键路径稳定性）
3. 回退策略：
   - 若 GPT-5.4 在某类任务中无显著收益，回退至 GPT-5.3-Codex 以控制预算。
4. 观测指标：
   - 首轮完成率
   - 重试次数分布
   - 单 issue 平均 token 成本
   - 从 `In Progress` 到 `Human Review` 的中位耗时

## 5. 风险与假设

- 风险：公开 benchmark 与 Symphony 私有任务分布不完全一致，真实收益需通过线上 A/B 观察验证。
- 风险：模型版本迭代较快，价格、能力、可用特性可能调整。
- 假设：当前 Symphony 主要负载为代码任务（符合仓库描述）；若后续任务类型转向多模态或重文档推理，路由策略需要重估。

## 6. 最终结论

在 2026-03-06 的公开信息下，不建议将 Symphony 全量单切到 GPT-5.4。

更优解是：
- 用 `GPT-5.3-Codex` 保持主路径吞吐与成本；
- 用 `GPT-5.4` 处理复杂、高风险、失败重试后的任务。

该策略在质量上限、交付速度和成本控制之间更均衡，且与 Symphony 当前无人值守编排机制更匹配。

## 7. 参考资料（官方）

1. OpenAI, Introducing GPT-5.4  
   https://openai.com/index/introducing-gpt-5-4/
2. OpenAI, Introducing GPT-5.3-Codex  
   https://openai.com/index/introducing-gpt-5-3-codex/
3. OpenAI API Docs, GPT-5.4 model page  
   https://platform.openai.com/docs/models/gpt-5-4
4. OpenAI API Docs, GPT-5.3-Codex model page  
   https://platform.openai.com/docs/models/gpt-5-3-codex
5. OpenAI, GPT-5.4 System Card  
   https://openai.com/index/gpt-5-4-system-card/
6. OpenAI, GPT-5.3-Codex System Card  
   https://openai.com/index/gpt-5-3-codex-system-card/
7. Symphony repo context  
   - `README.md`
   - `SPEC.md`
