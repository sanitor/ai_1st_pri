# AI 一小（AI 1st Pri.）技术方案

> 状态：架构已于 2026-08-13 收敛到 **Orca-backed companion overlay**。
> 原则：Orca 是唯一的 agent/worktree/terminal/session 后台；AI 一小只提供低注意力透明角色层。

## 1. 产品定位

AI 一小是一款常驻桌面边缘的 AI coding agent 状态前端。

每个 Orca 中的活动 agent session 对应一名坐在课桌后的学生：

- `working`：忙碌书写；
- `waiting` / `blocked`：举手等待用户；
- `done`：完成并保留 attention；
- 空闲但仍存活：安静等待；
- 中断或消失：显示失败／离开状态；
- hover：显示 Orca 已提供的任务名、prompt、工具或最后回复摘要；
- click：唤起 Orca 并定位到该 agent 的原生 terminal pane。

AI 一小不再实现自己的 agent 工作台。复杂交互、完整 TUI、diff、worktree、浏览器、远程主机、通知、恢复和多 agent 编排全部交给 Orca。

## 2. 产品边界

### 2.1 AI 一小负责

1. 跨平台透明、无边框、置顶 overlay；
2. 透明空白区鼠标穿透，角色区可 hover/click；
3. 把 Orca 的 worktree/agent 状态映射为角色、动作、attention 和气泡；
4. 保存纯展示偏好，例如班级名称、角色 skin、排序和 Compact/Expanded 模式；
5. 点击角色时通过 Orca CLI 聚焦准确 terminal。

### 2.2 Orca 负责

1. repo、worktree 和分支隔离；
2. agent 的安装、启动、hook、状态识别和恢复；
3. PTY、terminal renderer、scrollback、输入、resize 和进程生命周期；
4. Claude Code、Codex、OMP、Pi、OpenCode 等 agent 适配；
5. 多 agent 编排、task DAG、worker、消息、decision gate；
6. Agent Dashboard、通知、unread、远程主机和移动端；
7. 点击角色后用户实际操作的完整窗口。

### 2.3 明确删除的自研方向

正式产品不再建设以下模块：

- 自研 Session Manager；
- 自研 PTY / ConPTY 抽象；
- Flutter `xterm` 工作台；
- 每种 agent 的独立状态 adapter；
- OMP extension sidechannel；
- “唯一 Terminal 窗口”及其隐藏／恢复逻辑；
- 自己接管外部 terminal session。

`experiments/flutter_terminal_spike` 保留为 Windows 历史验证证据，不再是产品实现起点。在 Orca vertical slice 跑通前不删除，避免丢失已验证事实。

## 3. 总体架构

```mermaid
flowchart LR
    Overlay[AI 一小 Flutter Overlay\n透明角色、动画、气泡] -->|status/list/focus JSON| CLI[Orca CLI]
    CLI --> Runtime[Orca Desktop Runtime]
    Runtime --> Worktrees[Repos / Worktrees]
    Runtime --> Agents[Agent hooks / status / orchestration]
    Runtime --> PTY[PTY / terminals / session restore]
    Runtime --> OrcaUI[Orca Desktop UI]
    Overlay -->|click terminal handle| CLI
    CLI -->|activate worktree + terminal pane| OrcaUI
```

运行关系：

```text
Orca desktop/runtime = 后台与完整工作台
AI 一小            = 无传统主窗口的透明 companion overlay
```

“无窗口前端”是产品语义：没有自己的工作台或 terminal 主窗口；操作系统层仍需一个透明原生窗口承载角色并实现命中区域。

## 4. 为什么 Orca 覆盖后台需求

Orca 当前公开能力与本项目需求直接对应：

| AI 一小需求 | Orca 能力 |
| --- | --- |
| 多 agent 并行 | worktree-native session；同一 worktree 可有多个 agent terminal |
| 多 agent 状态 | `orca worktree ps --json` 返回 worktree 状态和 `agents[]` |
| Agent 类型 | `agents[].agentType`，支持 OMP、Pi、Claude、Codex 等 |
| 工作／等待／完成 | `agents[].state = working/blocked/waiting/done` |
| 任务和气泡摘要 | `displayName`、`taskTitle`、`prompt`、`toolName`、`toolInput`、`lastAssistantMessage` |
| 层级和子 agent | `paneKey`、`parentPaneKey`；Orca orchestration 维护 dispatch 拓扑 |
| attention | `worktree.unread`、`status`、agent waiting/blocked/done |
| 精确打开 session | `orca terminal switch --terminal <handle> --json` |
| 完整 TUI | Orca terminal + PTY + scrollback + session restore |
| 创建 worktree/agent | `orca worktree create --agent ... --prompt ...` |
| 结构化多 agent | Orca Runs、Tasks、Dispatches、Workers、Messages、Decision Gates |
| 跨主机 | SSH worktrees、Remote Orca Server、federated workers |

Orca 使用 MIT License，可以作为外部依赖，也允许未来在确有必要时贡献或维护小型上游改动。默认不 fork；优先依赖公开、版本匹配的 CLI 契约。

参考：

- [Orca GitHub](https://github.com/stablyai/orca)
- [CLI overview](https://www.onorca.dev/docs/cli/overview)
- [CLI reference](https://www.onorca.dev/docs/cli/reference)
- [Agents & sessions](https://www.onorca.dev/docs/model/agents-sessions)
- [Orchestration](https://www.onorca.dev/docs/cli/orchestration)

## 5. Orca Adapter

产品仅保留一个轻量 `OrcaAdapter`，它不是 agent adapter。

```dart
abstract interface class OrcaAdapter {
  Future<OrcaRuntimeStatus> status();
  Future<List<OrcaWorktreeSnapshot>> listWorktrees();
  Future<List<OrcaTerminalSnapshot>> listTerminals();
  Future<void> focusTerminal(String handle);
  Future<void> openOrca();
}
```

### 5.1 启动

1. 解析 `orca` 可执行文件；允许用户在设置中覆盖绝对路径；
2. 执行 `orca status --json`；
3. runtime 不可达时执行一次 `orca open --json`，随后重试 status；
4. 若仍失败，overlay 显示一个明确的“Orca 未运行／CLI 未注册”入口，不伪造 session；
5. 检查 agent hooks：`orca agent hooks status --json`。只提示用户修复，不静默修改权限模式。

所有调用使用 argv 数组直接启动进程，禁止拼接 shell command。

### 5.2 状态快照

首版使用公开 CLI：

```text
orca worktree ps --json
orca terminal list --json
```

`worktree ps` 是主数据源。关键字段：

```ts
type OrcaWorktree = {
  worktreeId: string;
  displayName: string;
  status: "active" | "working" | "permission" | "done" | "inactive";
  unread: boolean;
  agents: OrcaAgent[];
};

type OrcaAgent = {
  paneKey: string;                 // `${tabId}:${leafId}`
  parentPaneKey: string | null;
  state: "working" | "blocked" | "waiting" | "done";
  agentType: string | null;
  prompt: string;
  taskTitle: string | null;
  displayName: string | null;
  lastAssistantMessage: string | null;
  toolName: string | null;
  toolInput: string | null;
  interrupted: boolean;
  stateStartedAt: number;
  updatedAt: number;
};
```

`terminal list` 提供 `handle`、`worktreeId`、`tabId`、`leafId`。前端按以下键关联：

```text
agent.paneKey == terminal.tabId + ":" + terminal.leafId
```

稳定身份和临时身份必须分开：

- 角色稳定 key：`worktreeId + paneKey`；
- Orca terminal handle：仅为当前 runtime 的临时导航句柄；
- Orca 重启或收到 stale handle 后重新执行 `terminal list`，不缓存旧 handle 重试。

### 5.3 刷新策略

公开 CLI 当前没有 agent 状态 watch 命令。首版采用保守轮询：

- Expanded：1 秒；
- Compact 且存在 attention：1 秒；
- Compact 且无 attention：3 秒；
- Orca 不可达：指数退避到 15 秒；
- 只在 JSON 快照内容变化时发布 Flutter state；
- 上一次请求未完成时不并发发起下一次请求。

这是唯一可接受的首版轮询。若 CLI 进程启动成本在实测中不可接受，优先向 Orca 上游增加 `worktree watch --jsonl`；其次才考虑使用 Orca MIT 源码中的 runtime client/event stream。禁止读取 Orca 私有数据库或 Electron 内部文件。

### 5.4 点击角色

1. 从最新 terminal 快照找到该 `paneKey` 的 handle；
2. 执行：

```text
orca terminal switch --terminal <handle> --json
```

3. 该命令调用 `terminal.focus` 且导航目标为 host，会切换 Orca UI 到对应 worktree、tab 和 pane；
4. 若 handle stale，刷新 terminal list 后只重试一次；
5. 若 agent 行还在但 terminal 已不存在，角色进入 stopped/inactive，不打开错误 session；
6. 若 Orca 尚未启动，先 `orca open --json`，刷新后再聚焦。

AI 一小不发送 terminal 输入，不代理 TUI，也不自行恢复 terminal。

## 6. 统一角色状态

```ts
type CharacterState =
  | "idle"
  | "working"
  | "waiting_user"
  | "completed"
  | "failed"
  | "stopped";
```

映射优先级从高到低：

| Orca 事实 | 角色状态 | attention |
| --- | --- | --- |
| `agent.interrupted == true` | `failed` | true |
| `agent.state == blocked/waiting` | `waiting_user` | true |
| `agent.state == working` | `working` | false |
| `agent.state == done` | `completed` | true，直到 Orca unread 清除或下一 turn 开始 |
| worktree active/inactive 且 terminal 存活 | `idle` | false |
| 已知 agent terminal 从快照消失 | `stopped` | false |

`worktree.status == permission` 可作为 waiting 的 worktree 级兜底；`worktree.status == done` 可作为 completed 兜底。

公共 `worktree ps` 没有独立的任意进程崩溃原因字段。首版只把明确 `interrupted` 映射为 failed；其他 terminal 消失映射 stopped，不猜测 failed。结构化 orchestration worker 的 failed outcome 可在后续直接补充为更强证据。

### 6.1 Attention

Attention 是派生状态，不另建事实源：

```text
waiting/blocked
OR done and unread
OR interrupted
```

点击角色并成功聚焦 Orca 后，不由 AI 一小擅自清除 unread。Orca 是 unread 的唯一真源；下一次 `worktree ps` 决定角色是否收手。

## 7. Overlay 与桌面行为

角色层仍使用 Flutter Desktop，因为它只负责自绘 2D overlay：

- 单个透明、无边框、始终置顶窗口；
- Expanded：显示所有活动 agent；
- Compact：仅显示 attention agent；
- 单一窗口承载所有角色；
- 透明区域不拦截底层应用；
- 角色和气泡区域可交互；
- 不提供自己的 terminal、repo browser、设置主窗口或 agent dashboard。

平台原生能力：

- Windows：Flutter MethodChannel + `SetWindowRgn`；
- macOS：Flutter MethodChannel + 透明 `NSView.hitTest`；
- Linux：仍待 X11/Wayland 分别验证。

## 8. 角色与美术资产

唯一视觉基线：

```text
art/style-baseline/classroom-overlay-final-reference.png
```

批准风格为 **Hand-drawn Colored Pencil Classroom Chibi**：

- 高清非像素彩铅，实心深棕线条、自然毛糙边缘和低饱和暖色；
- 角色约 2–2.5 头身；
- 接近正投影的高视角；
- 导轨、学生、课桌、气泡和添加入口沿屏幕右缘排列；
- 文本由 Flutter 渲染，不烘焙进图片；
- Agent 差异由同一 rig 的 skin、发型、服装和配饰表达。

当前资产状态：

```text
art/style-baseline/classroom-overlay-final-reference.png  双角色批准视觉基线
art/rigging/student-olive/                         橄榄写字学生的可见像素参考
art/rigging/student-pose-candidates/               蓝色/橄榄完整姿态 AI 候选及 manifest
art/rigging/student-pose-skins/                    双角色五姿态透明候选和小尺寸 review
art/rigging/student-olive-production/               旧污染候选；NOT_APPROVED
art/rigging/build_pose_skins.py                     双角色整姿态候选构建器
art/rigging/build_paper_doll.py                     原子 RGBA 层验证器，当前拒绝旧层
experiments/flutter_overlay_spike/assets/
  paper_doll/skins/blue/                            蓝色学生 spike skin
  paper_doll/skins/olive/                           橄榄学生 spike skin
  paper_doll/rig.json                               双角色契约草案，approved=false
```

参考图包含两个不同角色，不是同一角色的两个动作：上方是蓝色长袖举手学生，下方是橄榄色短袖写字学生。现已分别锁定 identity，不再把蓝色的动作直接套给橄榄、也不把两人的脸或服装混用。

已生成并检查：

- 蓝色举手全身候选、蓝色写字候选；
- 橄榄写字全身候选、橄榄举手候选；
- 两角色无家具身体候选；
- 桌子、椅子、笔记本和铅笔候选；
- 两角色 120/150/180 px 显示尺寸 review。

这些候选说明 AI 能提供动作和隐藏区域的参考，但仍有身份、坐姿、家具比例、表情和 matte 漂移，因此全部保持 `productionApproved=false`。它们不是最终原子层，不能直接发布。

生产要求仍是：每个 skin 各自拥有 featureless head base、互斥 open/closed eyes、独立眉毛和嘴、身体、动作手臂、desk、chair、legs、notebook、pencil 等真 RGBA 原子层。候选 RGB 图必须经过逐层抠图、重建统一 canvas、contact sheet 和五姿态人工批准，才可进入 `build_paper_doll.py`。

## 9. macOS 透明窗口验证

`experiments/flutter_overlay_spike` 已完成 macOS 核心路径验证：

- `flutter build macos --debug` 通过；
- Debug 应用可启动，窗口透明、无边框、浮动并加入所有 Space；
- Dart 通过 `ai1st/overlay` 发布逻辑交互矩形；
- macOS runner 用 `NSView.hitTest` 只让交互区进入 Flutter；
- 在 2560 × 1440、1× 桌面上，以全屏底层命中验证器实测：空白区点击到达底层，学生区点击被 overlay 拦截；
- `flutter test` 的 6 个测试全部通过，其中 2 个覆盖 Orca JSON pane-handle 关联和 stale handle 刷新。

仍待：Retina 2×、混合缩放双显示器、跨 Space/全屏切换、滚动计数、长期 hover、休眠恢复。

## 10. Orca 依赖与风险

### 10.1 版本和契约

Orca 发布频繁，CLI flag 与 JSON schema 会变化。每次升级必须验证：

1. `orca status --json`；
2. `orca skills get orca-cli`；
3. `orca worktree ps --json` 的必需字段；
4. `orca terminal list --json` 的 pane 关联；
5. `orca terminal switch --terminal ... --json` 精确导航；
6. Claude、Codex、OMP 至少各一个工作／等待／完成状态样本。

解析器必须容忍新增字段；缺少必需字段时显示“不兼容的 Orca 版本”，不得降级为 terminal 文本解析。

### 10.2 2026-08-13 Orca vertical slice 结果

使用 Orca stable `1.4.180`、Claude Code `2.1.201`、Codex CLI `0.137.0`、OMP `17.1.8` 在 macOS 实机验证：

- `orca status --json` 达到 runtime/graph `ready`；项目已通过 `orca repo add` 注册；
- `orca agent hooks status --json` 确认 Claude、Codex hooks 已安装，OMP 状态由 Orca 的兼容状态通道提供；
- 三个 agent terminal 可同时创建并达到 `tui-idle`；实际无工具 prompt 观察到 OMP 和 Codex `done`、agent 类型、prompt 和 assistant message；
- Claude 首次普通启动在本机直接退出；带 bypass 参数重启后遇到 Claude 自身安全确认页。证明 terminal 生命周期可见，但本轮没有取得 Claude turn 状态样本；
- Codex 重建后遇到 CLI 自身升级提示，Orca 重启恢复该 pane，但处于不可写交互提示。因此多 agent 生命周期和恢复通过，三个 provider 的完整状态矩阵未全部通过；
- Overlay 真实执行 `worktree ps` + `terminal list`，从 0 个角色变为 1 个 OMP 角色，原生命中区域由 1 个增加为 2 个；
- 通过系统级鼠标事件点击该角色，Overlay 日志确认 `Focused Orca terminal`；直接 CLI receipt 同时确认 `navigated: true` 和正确 worktree/tab；
- Orca runtime 发生重启后，旧 Claude handle 返回 `terminal_handle_stale`，OMP 当前 handle 仍可精确聚焦；适配器测试确认 stale handle 会刷新一次并改用新 handle；
- Flutter macOS App Sandbox 会阻止 companion 调用用户安装的 `orca` CLI；验证项目已在 Debug/Profile 与 Release entitlements 中关闭 App Sandbox。这是当前外部 CLI 架构的必要打包条件。

结论：**Orca-backed companion 的核心闭环通过**：结构化状态 → 角色 → 点击 → Orca 精确 pane。Claude/Codex 首启提示属于 provider/CLI 前置交互，后续验收应先完成一次人工 onboarding，再补齐 working/waiting/done 状态矩阵。

### 10.3 已知上游风险

截至 2026-08-13，Orca issue [#13488](https://github.com/stablyai/orca/issues/13488) 报告 macOS `orchestration worker-start --worktree new-child --agent ...` 的 prompt submit 启动竞态，状态可能报告 ready 但 prompt 留在 composer。它影响“由 AI 一小直接派发新 worker”的可靠性，不影响本轮只读状态和 terminal focus vertical slice。

因此首版 AI 一小不提供 agent 创建／派发 UI。若以后增加，必须：

- 使用已修复并验证的 Orca 版本；或
- 拆分 create → `terminal wait --for tui-idle` → dispatch，并确认真实 turn 已开始；
- 不把 `input_accepted` 当作任务已运行。

### 10.4 外部依赖

Orca 是必需运行时，不做“无 Orca 模式”。缺少 Orca 时产品给出安装／注册 CLI 指引，不回退到自研 PTY。

遥测遵循 Orca 自己的设置；用户可用 `DO_NOT_TRACK=1` 或 `ORCA_TELEMETRY_DISABLED=1` 关闭。AI 一小不转发 prompt、terminal 输出或文件内容。

## 11. 首个 vertical slice

1. 安装并启动稳定版 Orca；
2. 在 Orca 启动 Claude、Codex、OMP 三个 session；
3. AI 一小读取 `worktree ps` 和 `terminal list`；
4. 一个 agent 工作时对应学生进入 working；
5. 一个 agent waiting/blocked 时学生举手；
6. 一个 agent done 时保持 attention；
7. 点击任一学生，Orca 前台打开并准确定位到对应 terminal pane；
8. 用户在 Orca 继续交互；
9. AI 一小从下一次 Orca 快照同步新状态；
10. Orca 重启后 handle 刷新，角色不串 session。

该 vertical slice 通过后再做 mixed-DPI、多显示器、Linux、状态流式订阅和正式 production rig。

## 12. 验收标准

### Orca-backed session

- 同时显示至少 10 个、跨 worktree/agent 类型的活动 session；
- working/waiting/done 在 2 秒内反映到角色；
- 不解析 terminal output；
- Orca 重启后自动恢复；
- 点击每个角色都定位到正确 terminal，不串 pane；
- stale handle 只刷新重试一次；
- Orca 不可用时状态明确。

### Overlay

- 透明空白区不阻挡点击和滚动；
- 角色区 hover/click 稳定；
- Compact 显示全部 attention agent；
- 多显示器、缩放、全屏和 Space 行为记录为平台矩阵；
- overlay 自身没有传统主窗口或 terminal。

### 美术

- 最终 rig 使用真 RGBA 透明；
- 同一角色所有状态共用 rig 和比例；
- 隐藏肩、腕、颈连接补全；
- 在 120–180 px 显示高度仍清晰；
- 与唯一批准基线逐层对齐。
