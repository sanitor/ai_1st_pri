# AI 一小 3D 迁移提案（归档）

> 以下为此前的候选方案及验证记录，冻结 Flutter 等安排已撤销。当前实施依据见[技术方案](technical-design.md)。进入 3D 阶段后再评估本提案。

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
    GodotMain[AI 一小 Godot 主窗口\n透明 3D 角色、气泡、设置] -->|status/list/focus JSON| Orca[Orca CLI]
    Orca --> Runtime[Orca Desktop Runtime]
    Runtime --> Worktrees[Repos / Worktrees]
    Runtime --> Agents[Agent hooks / status / orchestration]
    Runtime --> PTY[PTY / terminals / session restore]
    Runtime --> OrcaUI[Orca Desktop UI]
    GodotMain -->|click terminal handle| Orca
    Orca -->|activate worktree + terminal pane| OrcaUI
```

运行关系：

```text
Orca desktop/runtime = 后台与完整工作台
AI 一小 Godot        = 唯一产品主窗口，负责透明桌面角色层与轻量设置
Flutter spike         = 迁移期参考实现，完成迁移后不再作为产品运行时
```

“主窗口迁移到 Godot”是最终架构决策：Godot 直接拥有产品窗口、透明命中、3D 渲染、动画、气泡和设置页；不把 Godot 嵌入 Flutter，也不长期维护 Flutter → Godot 的渲染桥。Orca 仍是 agent/worktree/terminal/session 的唯一事实源。

迁移期间可保留现有 Flutter overlay 作为行为基线和回退验证工具，但不得继续扩展 Flutter 角色渲染或新增 Flutter 专属产品能力。

## 3.1 Godot 主窗口技术选型

Godot 4.x 作为产品主窗口和角色运行时，使用 MIT 许可的 Godot editor/runtime。角色资产采用 Blender 制作、glTF 2.0/GLB 交付，必要时兼容 VRM 1.0；Godot 官方将 glTF 2.0 列为推荐 3D 场景格式。

运行时结构：

```text
Godot root Window
├── OverlayController       Orca 快照、状态映射、排序、刷新
├── TransparentWindow       无边框、置顶、屏幕边缘定位、点击穿透
├── ClassroomOverlay        正交 Camera3D + 透明 WorldEnvironment
│   ├── StudentSlot × N     每个 agent 一个实例和命中区域
│   ├── CharacterBody       Skeleton3D + MeshInstance3D + AnimationTree
│   └── BubbleLayer          Godot Control 绘制摘要和 attention
└── SettingsWindow          轻量展示偏好，不承载 terminal/worktree
```

视觉约束：使用正交相机、固定高视角和统一基准尺寸；Toon/MToon 材质负责分层明暗、描边和低饱和配色；角色的状态动画、表情、服装和道具属于 Godot 场景/动画资源，不再由 PNG 图层坐标和 Flutter AnimationController 拼接。

Godot 主窗口必须先支持 macOS 和 Windows；Linux、Retina、混合 DPI、多显示器、全屏和跨 Space 作为独立平台矩阵验收，不得因为 macOS 可用就默认为跨平台完成。

## 3.2 Godot 与 Orca 的边界

最终产品不保留 Flutter 控制面。Godot 直接使用 argv 数组启动 `orca` CLI 子进程，解析公开 JSON 输出，并执行 `terminal switch --terminal <handle> --json`；禁止读取 Orca 私有数据库、终端字节流或 Electron 内部文件。

Godot 只维护一个轻量 Orca adapter：

```text
status() -> runtime 可用性
list_worktrees() -> worktree 与 agent 快照
list_terminals() -> 临时 terminal handle
focus_terminal(handle) -> 精确导航 Orca
open_orca() -> 启动或唤起 Orca
```

角色状态、稳定身份、stale handle 刷新、轮询退避和 attention 规则沿用第 5、6 节，不因渲染引擎迁移而改变。Godot 只消费结构化快照，不实现 agent-specific adapter、PTY 或 terminal renderer。

迁移期允许一个短命的 Dart/Flutter sidecar 作为 Orca adapter 兼容层，但它只能输出版本化 JSONL，不得创建窗口、绘制角色或拥有状态真源；Godot 直连 Orca 验证通过后必须删除该 sidecar，避免双 adapter 和双状态。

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

```text
class OrcaAdapter:
    status() -> runtime 可用性
    list_worktrees() -> worktree 与 agent 快照
    list_terminals() -> 临时 terminal handle
    focus_terminal(handle)
    open_orca()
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
- 只在 JSON 快照内容变化时发布 Godot state；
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

## 7. Godot 主窗口与桌面行为

最终产品窗口由 Godot 拥有，不再由 Flutter Desktop 承载角色层：

- 单个透明、无边框、始终置顶的 Godot 主窗口；
- 正交 Camera3D 固定在右缘 classroom overlay 场景；
- Expanded：显示所有活动 agent；
- Compact：仅显示 attention agent；
- 透明区域不拦截底层应用，角色、气泡和设置入口可交互；
- Godot Control 层负责气泡、Compact/Expanded 切换和轻量展示设置；
- 不提供自己的 terminal、repo browser、agent dashboard 或 PTY。

平台实现顺序：

1. macOS：透明 `Window`、无边框、浮动、加入所有 Space；Godot 视口命中测试按角色/气泡矩形和透明区域分流。
2. Windows：透明窗口、置顶和非矩形/逐像素命中按 Godot 4.x 实际导出结果验证；若引擎默认行为不足，只在 Godot 平台层补充最小 native window code，不恢复 Flutter 窗口。
3. Linux：在 X11 与 Wayland 分别验证，不作为 macOS/Windows 完成的隐含承诺。

窗口、渲染和状态必须同进程、同一 Godot 主窗口内完成。不得引入 LibGodot、Godot-in-Flutter、WebView 或第二个 renderer 进程作为正式方案；这些方案会重新引入本次迁移要消除的嵌入和窗口同步复杂度。

## 7.1 Flutter 迁移边界

Flutter overlay 是迁移期 spike，不是最终产品架构：

| 能力 | 迁移前 Flutter | 迁移后 Godot |
| --- | --- | --- |
| Orca CLI 调用 | 暂时保留 | Godot `OS.create_process`/子进程 adapter |
| JSON 解析和状态映射 | 参考实现 | Godot adapter 的唯一实现 |
| 透明主窗口 | 参考验证 | Godot 主窗口 |
| 角色、动画、相机、材质 | 旧 PNG 层叠，仅作对照 | Godot 3D 场景、Skeleton3D、AnimationTree、Toon/MToon |
| 气泡、Compact/Expanded | 参考行为 | Godot Control |
| 点击命中和 Orca focus | 参考行为 | Godot 命中区域 + adapter |
| 设置 | 不扩展 | Godot 轻量设置页 |

迁移不是“Flutter 和 Godot 长期双前端”：

- 先冻结 `experiments/flutter_overlay_spike` 的角色和窗口功能，只保留 Orca 契约、状态映射、点击行为和平台测试作为迁移基线；
- Godot PoC 达到第 12 节验收后，把主产品入口、资源和文档切换到 Godot；
- 删除或归档 Flutter 产品代码、PNG paper-doll 运行时和 Flutter 专属资产声明；
- Orca 状态模型和稳定身份规则保持不变，避免迁移时改变产品语义；
- Flutter 不作为 sidecar、控制面或 renderer 继续运行。

迁移期允许用固定 JSON fixture 驱动 Godot，不允许以 fixture 替代真实 CLI 验收。最终 Godot adapter 必须覆盖 status、worktree ps、terminal list、focus、stale handle refresh 和 Orca restart。

## 8. 角色与美术资产

唯一视觉基线：

```text
art/style-baseline/classroom-overlay-final-reference.png
```

批准风格为 **Hand-drawn Colored Pencil Classroom Chibi**。最终不再追求把 AI 生成的 2D 图层直接拼成纸娃娃，而是把该基线转译为可维护的 3D 角色设计：

- Blender 建模和绑定；
- glTF 2.0/GLB 作为 Godot 交付格式，VRM 1.0 只在需要 humanoid/表情互操作时使用；
- 正交相机和固定高视角保持原批准构图；
- 低面数、夸张比例、低饱和暖色和手绘纹理保持原视觉语言；
- Toon/MToon 材质提供分层明暗、描边和透明背景；
- 角色状态由 AnimationTree 管理，皮肤、服装、头发、脸部表情和桌面道具由明确的节点、材质、mesh 或骨骼附件表达；
- 文本和状态气泡由 Godot Control 绘制，不烘焙进角色纹理。

旧资产只作为迁移参考和验收对照：

```text
art/style-baseline/                         批准的构图与风格参考
art/rigging/student-pose-candidates/       AI 姿态候选，禁止直接作为运行时资产
art/rigging/student-pose-skins/            旧 2D 透明候选，迁移后归档
art/rigging/student-olive-production/      旧污染候选；NOT_APPROVED
experiments/flutter_overlay_spike/assets/   Flutter 纸娃娃 spike，迁移后删除或归档
```

Godot 生产资产契约：

```text
assets/characters/<skin>/character.glb
assets/characters/<skin>/character.tres
assets/characters/<skin>/animations/*.tres
assets/characters/<skin>/materials/*.tres
assets/characters/<skin>/accessories/*.tscn
assets/characters/<skin>/manifest.json
```

每个 skin 必须至少提供 `idle`、`working`、`waiting_user`、`completed`、`failed` 五种可播放状态，并拥有统一的坐姿、锚点、显示高度和命中边界。换 skin 不得改变 `sessionId`、状态契约或布局测量。

AI 可以辅助生成概念图、材质草稿和隐藏区域参考，但不得直接生成未经人工检查的 mesh、rig、碰撞边界或正式角色资源。每次资产导入必须检查骨骼命名、rest pose、动画命名、材质透明、描边、正交相机比例和 120–180 px 显示清晰度。

## 9. Godot 主窗口迁移验证

现有 Flutter macOS 透明窗口和原生命中区域测试是迁移基线，不再是最终实现。Godot 版本必须重新实测：

- Godot debug 主窗口可启动，透明、无边框、浮动并按平台要求加入 Space/桌面；
- 正交相机渲染单个 GLB 角色，透明背景无黑边、预乘 alpha 和描边正确；
- `idle`、`working`、`waiting_user`、`completed`、`failed` 状态过渡稳定；
- 同一场景至少 10 个角色实例，状态和 skin 独立更新；
- 空白区点击到达底层应用，角色/气泡区点击回传并聚焦正确 Orca terminal；
- Retina/1×、混合 DPI、双显示器、全屏和跨 Space 的窗口位置、比例和命中坐标分别记录；
- Godot 直接调用 `orca` CLI，真实 JSON 快照、stale handle 和 Orca 重启均通过；
- Flutter 不启动、不绘制、不参与最终产品运行时。

仍待：Windows 逐像素透明窗口兼容性、macOS Retina、混合缩放双显示器、Linux X11/Wayland、长期 hover、休眠恢复、资源占用和正式发布签名。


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
## 10.5 Godot 迁移实施阶段

### 阶段 A：冻结 Flutter 基线

- 固定现有 Flutter overlay 的 Orca JSON、状态映射、排序、Compact/Expanded、点击聚焦和 stale handle 测试结果；
- 停止新增 Flutter 角色资产、AnimationController 和产品窗口能力；
- 将现有 2D PNG 资源标为迁移参考，不再宣称 production-ready。

### 阶段 B：Godot 窗口与渲染骨架

- 新建 Godot 4.x 主窗口工程，不嵌入 Flutter；
- 完成 macOS 透明、无边框、置顶、右缘定位和角色区域命中；
- 完成 Windows 对等窗口行为，记录逐像素透明和 click-through 的实际限制；
- 用固定 fixture 渲染正交相机、透明背景、单个 GLB、Toon 材质和基础 Control 气泡；
- 先不导入最终美术，不以临时模型质量判断窗口和渲染架构。

### 阶段 C：角色契约与动画

- 确定 Skeleton3D 骨骼命名、rest pose、动画库和 accessory attach points；
- 实现五种统一状态及可重复过渡；
- 实现两套 skin/配件并验证锚点、显示高度、排序和命中边界不漂移；
- 在 10–15 个角色实例下测量帧率、CPU、GPU、内存和长期运行稳定性。

### 阶段 D：Godot 直连 Orca

- 在 Godot 内实现 argv 安全的子进程调用和 JSON schema 校验；
- 迁移 `worktree ps`、`terminal list`、focus、stale handle refresh、runtime restart；
- 以真实 Orca 运行时替换 fixture，保留 fixture 作为确定性回归输入；
- 通过角色点击完成 Orca 精确 worktree/tab/pane 导航。

### 阶段 E：主窗口切换与清理

- Godot 通过第 12 节验收后成为唯一产品入口；
- 删除或明确归档 Flutter 产品运行时、PNG paper-doll runtime、Flutter sidecar 和旧窗口描述；
- 更新打包、安装、签名、资源目录、CI、README 和技术设计；
- 最后再处理正式角色资产、更多 skin、Linux、混合 DPI 和性能优化。

## 11. Godot 主窗口 vertical slice

1. 用固定 fixture 启动 Godot 主窗口，验证正交相机、透明背景、Toon 材质和单角色场景。
2. 在 Godot 中完成 `idle`、`working`、`waiting_user`、`completed`、`failed` 五种状态和状态过渡。
3. 加入第二套 skin/配件，确认 skin 切换不改变角色锚点、显示高度或 session identity。
4. 在 macOS 和 Windows 各显示至少 10 个角色，独立更新状态、attention、排序和 Compact/Expanded 模式。
5. Godot 直接读取真实 Orca `worktree ps --json` 与 `terminal list --json`，不再依赖 Flutter 或 sidecar。
6. 点击角色或气泡，Godot 执行 Orca terminal focus 并定位到准确 worktree/tab/pane。
7. 重启 Orca，确认 stale handle 只刷新一次，角色不串 session。
8. 记录透明窗口、DPI、多显示器、全屏/Space、资源占用和长期运行结果。

该 slice 通过后，迁移产品入口到 Godot，归档 Flutter overlay spike；随后再做正式角色资产、更多 skin、Linux 和发布签名。

## 12. 验收标准

### Godot 主窗口

- macOS 和 Windows 都由 Godot 启动唯一产品主窗口；Flutter 不启动、不绘制、不参与运行时；
- 窗口透明、无边框、置顶，角色/气泡区域可交互，透明区域点击穿透到底层应用；
- 正交相机、统一锚点和 120–180 px 显示高度下的角色比例稳定；
- 10 个以上角色可独立切换 skin、状态、attention 和排序；
- `idle/working/waiting_user/completed/failed` 均有可见且可重复的动画结果；
- Toon/MToon 材质在透明背景无黑边、错误 premultiplied alpha 或不可接受描边伪影；
- Retina/1×、混合 DPI、双显示器、全屏和跨 Space 的结果有明确平台记录。

### Orca-backed session

- 同时显示至少 10 个、跨 worktree/agent 类型的活动 session；
- working/waiting/done 在 2 秒内反映到角色；
- 不解析 terminal output；
- Godot 重启或 Orca 重启后自动恢复；
- 点击每个角色都定位到正确 terminal，不串 pane；
- stale handle 只刷新重试一次；
- Orca 不可用时状态明确，不伪造 session。

### 迁移完成条件

- Godot adapter 成为唯一 Orca adapter；
- Flutter sidecar、Flutter 角色渲染和 PNG paper-doll runtime 已删除或明确归档；
- 文档、打包入口、资源目录和 CI 不再把 Flutter overlay 描述为产品主窗口；
- 角色资产来自可复现的 Blender → glTF/GLB → Godot 导入流程；
- 旧 Flutter spike 的测试结果保留为历史基线，不被误报为 Godot 验证结果。
