# SKH-75: Vibe Setup 实现分析

## 目标与结论

这套 vibe setup 的本质不是“多个平级 AI 各自发挥”，而是一个以 `core dev agent + human` 为决策内核、其余 agent 做并行外包与反馈回流的编排系统。

系统的关键点有三条：

1. 决策收敛在长程会话（你 + cc），避免高不确定问题在多 agent 间发散。
2. 其余 agent 分工按“输入源和产出形态”切开，统一通过 issue/PR/commit/webhook 交换状态。
3. 用 issue 状态机和分支纪律把信息流绑定到执行流，降低上下文漂移。

## 角色到组件映射

| 角色 | 主要触发器 | 核心输入 | 核心输出 | 系统落点 |
| --- | --- | --- | --- | --- |
| core dev agent | 你与 cc 的持续会话 | 产品目标、约束、取舍 | 主计划、优先级、关键架构决策 | `main` 上的主线推进与策略更新 |
| research agents | 定时任务 / 新收藏事件 | GitHub Stars、X 书签 | 研究计划、候选方案、风险清单 | GitHub Issues（计划型 issue） |
| dev agents | issue 创建/进入可执行状态 | 单个 issue 的 AC/上下文 | 功能分支代码、提交、PR | `issue -> branch -> PR` |
| test agents | PR 更新 / CI 结果 / 定时轮询 | 代码 diff、失败日志、覆盖率报告 | review 评论、补测 PR、覆盖率改进 | 各 feature 分支与 PR review |
| marketing agents | commit/merge 事件 | commit message、变更摘要、产品价值点 | 文案、配图、短视频脚本/素材 | shipcast 或内容仓库 |
| hook agents | webhook 事件总线 | issue/PR/CI/commit 事件 | 路由消息、触发下游 agent | webhook handlers + queue |

## 端到端实现链路

### 1. 策略层（Human-in-the-loop）

- 你与 cc 在长程会话中定义问题空间、验收标准、优先级。
- 结论沉淀为可执行 issue 模板（目标、AC、验证、边界）。
- 这一步只做“收敛与定向”，不把探索噪声直接扩散给执行 agent。

### 2. 研究层（Research -> Plan）

- research agents 从 GitHub Stars / X 书签抓信号，按主题聚类。
- 每个主题输出计划 issue：
  - 问题定义
  - 方案比较
  - 风险与验证路径
  - 建议是否进入开发队列
- 输出是“计划工单”而不是直接代码，避免错误假设直接污染主开发流。

### 3. 开发层（Issue -> Branch -> PR）

- dev agents 监听“可执行 issue”并强制一 issue 一分支。
- 分支命名与 issue 绑定（例如 `feature/SKH-75-*`），保证追踪清晰。
- agent 在分支内完成实现、验证、提交、PR，禁止直接改 `main`。

### 4. 质量层（24/7 Test Review Loop）

- test agents 对活跃分支持续执行：
  - 静态检查与测试增补
  - PR review 评论
  - 覆盖率缺口定位与补测
- 目标不是一次性“测完”，而是持续压缩回归风险和盲区。

### 5. 传播层（Commit -> Marketing Assets）

- marketing agents 订阅 commit/merge 事件，抽取“可传播增量”：
  - 用户价值变化
  - 前后对比
  - 可视化素材点
- 产出文案、图片、短视频脚本，并同步到 shipcast 流程。

### 6. 协同层（Webhook Mesh）

- hook agents 作为总线，把上游事件转换为下游可消费任务。
- 典型路由：
  - issue created -> dev queue
  - PR updated -> test queue
  - commit merged -> marketing queue
  - CI failed -> dev + test escalation
- 通过幂等键（issue id / pr sha / delivery id）防止重复触发。

## Human-in-the-loop 的必要性与边界

### 不可替代部分

- 模糊问题的目标函数设定（到底优化什么）。
- 高代价取舍（速度 vs 稳定性、技术债 vs 交付节奏）。
- 多方案冲突时的最终裁决与责任承担。

### 可替代部分

- 信息收集、初步方案归纳、模板化实现、回归测试扩展、素材批量生产。
- 条件是：输入格式稳定、验收标准明确、反馈闭环完整。

### 实际运行模式

- 人负责“定义正确问题 + 最终选择”。
- agent 负责“并行试探 + 快速回传 + 持续执行”。
- 这正是你描述的深度参与模式：把认知瓶颈保留在人类环节，把执行瓶颈外包给 agent。

## 风险与治理

| 风险 | 典型表现 | 治理机制 |
| --- | --- | --- |
| 状态漂移 | issue/PR 状态与真实进度不一致 | 单一 workpad 源、状态机守卫、自动对账任务 |
| 噪声反馈 | research/test 评论过多、价值低 | 评论分级（blocking/non-blocking）、SLA 和阈值 |
| 重复劳动 | 多 agent 重复研究/重复修复 | 任务去重键、结果缓存、已知结论索引 |
| 错误传播 | 错误计划被多个下游 agent 放大 | 上游计划必须含验证条目，关键路径需人工 gate |
| 分支污染 | dev agent 跨 issue 改动 | 一 issue 一分支 + PR 范围审计 |
| 营销失真 | 宣传与实际能力不匹配 | 素材必须引用 commit/PR 证据与可复现演示 |

## 最小可运行实现（MVP 编排）

1. 事件源：Linear + GitHub + CI webhook。
2. 路由层：一个 webhook gateway，将事件标准化写入队列。
3. 执行层：
   - research worker
   - dev worker
   - test worker
   - marketing worker
4. 状态存储：issue/pr/commit 级别的幂等与处理状态表。
5. 人工 gate：仅在 `计划批准`、`PR 合并`、`对外发布` 三处保留强制人工确认。

这套结构能保留你当前“深度 human-in-the-loop”优势，同时把重复性高的执行链路并行化和产品化。
