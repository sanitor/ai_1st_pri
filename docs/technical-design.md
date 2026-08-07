# AI 一小（AI 1st Pri.）技术方案草案

> 状态：讨论稿  
> 目标：明确首版产品边界、关键技术风险和可验证的实现路径。本文中的选择均可在讨论后修改。

## 1. 产品概念

AI 一小是一款常驻桌面的 AI Coding Agent 交互应用。

屏幕右边缘以正交高视角排列一列紧凑课桌，每张课桌后坐着一名大头短身的高清 2D 小学生。每名小学生代表一个活跃的 AI coding session，例如 Claude Code、Codex 或 Oh My Pi。不同 agent 使用不同角色形象，角色动作反映 session 当前状态：

- 空闲：发呆、眨眼或打哈欠；
- 工作中：脑袋冒烟、翻书或忙碌书写；
- 等待用户决策：举手；
- 当前任务完成：举手或展示作业本；
- 执行失败：趴桌或冒问号；
- 鼠标悬停：显示当前任务和状态气泡；
- 点击角色：打开该 session 的完整 TUI。

视觉方向是原创的图形化 Q 版校园 JRPG：大头短身、清晰赛璐璐色块、明确表情和紧凑教室座位关系。可以吸收既有 Q 版 JRPG 的高层比例与绘制语法，但不复制其角色、服装、素材、字体、标志、UI、配色或具体构图。

## 2. 首版假设

当前推荐按以下边界设计首版：

1. 跨平台首发，Windows 11 作为第一验证平台；
2. session 必须由 AI 一小启动和托管；
3. 首先完整接入一种 agent，再扩展到其他 agent；
4. 桌面右侧角色层与唯一的 Terminal 窗口分离；
5. 主界面关闭操作只进入 Compact Mode，应用继续驻留系统托盘，不中断正在运行的 session；
6. 暂不支持接管已经在 Windows Terminal、VS Code Terminal 等外部终端中运行的 session。

其中第 2 条是最重要的架构边界，详见“Session 所有权”。

这里的“跨平台首发”不是要求所有平台同时具备完全相同的桌面行为。核心 session、Agent Adapter、状态机和终端协议保持跨平台；透明角色层、鼠标穿透、高 DPI、多显示器和全屏行为则通过 Flutter 桌面插件与少量平台原生代码分别实现和验证。Windows 先验证 Flutter Desktop + ConPTY，macOS 和 Linux 随后验证各自的窗口和 PTY 差异。Wayland、macOS 透明窗口限制等无法统一的行为必须在验收标准中单独列出。

## 3. 推荐技术栈

| 层 | 推荐方案 | 说明 |
| --- | --- | --- |
| 桌面运行时与 UI | Flutter Desktop | 单一 Dart UI 代码覆盖 Windows、macOS、Linux，适合自绘高清 2D 角色和动画 |
| 原生窗口能力 | Flutter desktop plugin + 平台代码 | 负责透明、置顶、贴边、鼠标穿透、托盘和窗口生命周期 |
| 角色动画 | Flutter Widget / CustomPainter + high-resolution layered assets | 使用透明 WebP/PNG 与分层动画，不依赖像素 Sprite Sheet |
| TUI | Windows Spike 使用 `xterm` 4.0.0 | 已覆盖 OMP 实际 VT 序列、同步屏幕更新、光标、选择和 resize；OMP 不使用标准 `?1049` alternate screen |
| PTY | Windows Spike 使用 `pty2` 0.5.3 | 已通过 ConPTY 托管 PowerShell 和两个 OMP TUI；macOS/Linux 的 PTY 实现仍待验证 |
| UI 状态 | Dart 事件模型 | 只承载 session 元数据和低频状态，不承载终端字节流 |
| 配置持久化 | JSON | 首版保存 agent 配置、窗口位置和项目记录即可 |

### 3.1 为什么选择 Flutter

AI 一小的界面不是传统表单工具，而是一个常驻桌面的自绘角色场景。Flutter 的桌面支持覆盖 Windows、macOS、Linux，自绘渲染适合高清 2D 角色、课桌队列、气泡、发光边、Expanded/Compact 布局和高频动画，同时避免 Web UI 和 Electron 运行时。

首轮验证项目使用 `window_manager` 检查透明、无边框、始终置顶、右侧贴靠、鼠标穿透和阻止关闭等能力。该插件提供三平台支持与 `setIgnoreMouseEvents`，但具体窗口行为仍必须在每个平台实机验证。

Flutter 不解决 PTY 和终端模拟问题。正式架构仍需选择或实现 native terminal renderer，并通过 Dart FFI 或 federated plugin 接入各平台 PTY。这是当前最主要的技术风险。
## 4. 总体架构

```mermaid
flowchart LR
    O[Flutter 透明角色层<br/>桌子、学生、气泡] -->|Dart 状态事件| M[Session Manager]
    T[Flutter Terminal 窗口<br/>Native Terminal Renderer] -->|输入与 resize| M
    M --> P[跨平台 PTY 层<br/>FFI / Federated Plugin]
    P --> P1[Claude Code]
    P --> P2[Codex]
    P --> P3[Oh My Pi]
    P1 --> A[Agent Adapter]
    P2 --> A
    P3 --> A
    A --> S[统一 Session 状态机]
    S --> O
    M -->|PTY 原始输出| T
```

### 4.1 Flutter 应用与 Session Manager

Session Manager 是控制面，可以运行在 Dart isolate 或独立原生后台组件中，负责：

- 通过 Flutter desktop plugin 管理角色层、Terminal 和托盘生命周期；
- 通过 FFI 或 federated plugin 启动、关闭和监控 PTY；
- 保存 session 元数据；
- 接收 Agent Adapter 的结构化状态事件；
- 向角色层发布低频状态变化；
- 将 PTY 原始字节流直接送入对应 terminal controller；
- 管理应用缩小、显式退出和运行中 session 的关闭策略。

终端字节流不进入全局 UI 状态。角色层只消费聚合后的 session 状态，避免高频 PTY 输出触发无意义的 Widget rebuild。

### 4.2 右侧角色层（Desktop Overlay）

这里的 Overlay 指一个透明、无边框、始终位于其他应用上方的桌面窗口。它不是弹窗或遮罩层，只负责显示课桌、小学生和状态气泡。透明空白区域应该允许鼠标穿透到底下的 VS Code、浏览器等应用。

角色层有两种显示模式：

- **Expanded Mode**：右侧同时显示所有活跃 session 的课桌和小学生；
Expanded Mode 中的座位不是互相独立的 UI 卡片：所有学生和课桌保持等比例，以接近正投影的高视角沿纵深紧凑叠放；前排学生的头部允许遮住后排学生的腿部和部分桌腿，不使用近大远小缩放。
- **Compact Mode**：用户缩小主界面后，角色层收缩成屏幕右侧的发光边缘。所有需要用户关注的 session 都显示对应的举手小朋友，从右侧边缘探出半个身子，不做优先级筛选，也不轮换。
举手小朋友沿右侧发光边缘纵向排列；数量较多时压缩间距，确保所有举手小朋友同时可见，不使用滚动或优先级隐藏。

Compact Mode 不停止应用、不停止 session，也不等同于退出。点击任意举手小朋友后恢复角色层，并打开对应 session 的唯一 Terminal 窗口。

角色层只订阅 session 元数据和状态，不接收终端输出。首版使用单个角色层窗口承载所有学生，而不是每名学生一个窗口，便于统一排序、动画、气泡定位和多显示器布局。

需要重点验证高 DPI、多显示器、动态工作区和全屏应用：各平台的逻辑坐标、物理坐标、窗口层级和鼠标穿透行为不能直接假定一致。
### 4.3 唯一 Terminal 窗口

所有 session 共用一个可复用的 Flutter Terminal 窗口，同一时间只呈现一个 session 的完整 TUI：

- 点击学生后显示 Terminal 窗口，并切换到对应 session；
- 同一个 session 不允许创建多个 TUI 窗口；
- 每个 session 保持自己的 terminal model 和 PTY，但不同时展示多个 Terminal 窗口；
- 关闭 Terminal 窗口只隐藏窗口，不结束 PTY；
- 输入、粘贴和 resize 直接发送给当前 session；
- PTY 输出直接写入对应 terminal model，不经过角色层状态模型。

单一 Terminal 窗口减少窗口层级、焦点、位置记忆和批量关闭问题，也符合“多个小学生、一次只和一个学生面对面交流”的交互模型。切换 session 时需要明确显示当前 agent、项目路径和 session 名称，避免用户误把输入发给错误的 agent。

## 5. Session 所有权

### 5.1 推荐：由 AI 一小启动 session

用户在应用中选择：

- agent 类型；
- working directory；
- 启动命令及参数；
- 可选环境变量。

Session Manager 通过跨平台 PTY 插件或 FFI 启动对应 CLI。这样应用天然拥有：

- PTY 输入和输出；
- agent 类型；
- working directory；
- PID、退出码和进程生命周期；
- 终端 resize；
- 点击学生后重新显示完整 TUI 的能力。

### 5.2 为什么不直接接管外部 session

已经在 Windows Terminal、PowerShell 或 VS Code Terminal 中运行的进程，其 PTY 属于原终端。AI 一小可以扫描到进程，但通常不能重新接管原 PTY，因此无法可靠地展示原来的完整 TUI 或向它发送输入。

未来若需要支持外部启动，可以提供包装命令：

```text
ai1st claude
ai1st codex
ai1st omp
```

由一个独立本地 broker 拥有 PTY，再允许外部 terminal 和桌面应用作为客户端连接。这相当于实现一个轻量 PTY multiplexer，复杂度明显高于首版的应用内托管模式。

## 6. Session 状态机

建议统一状态定义为：

```ts
type SessionState =
  | "starting"
  | "idle"
  | "working"
  | "waiting_user"
  | "completed"
  | "failed"
  | "stopped";
```

| 状态 | 含义 | 角色表现 |
| --- | --- | --- |
| `starting` | 正在启动 agent | 整理书本、坐下 |
| `idle` | session 存活，但没有待处理任务 | 发呆、眨眼、打哈欠 |
| `working` | agent 正在思考、调用工具或执行任务 | 冒烟、翻书、忙碌书写 |
| `waiting_user` | 等待权限、选择、补充信息或确认 | 举手，显示问题摘要 |
| `completed` | 当前任务完成，但用户尚未查看 | 举手或展示作业本 |
| `failed` | 当前任务失败或进程异常 | 趴桌或冒问号 |
| `stopped` | session 已结束 | 离开座位，桌子随后移除 |

### 6.1 Attention 不能等同于 State

建议单独维护 `attention`：

```ts
interface SessionStatusEvent {
  sessionId: string;
  state: SessionState;
  summary?: string;
  attention: boolean;
  source: "hook" | "protocol" | "terminal" | "process" | "heuristic";
  timestamp: number;
}
```

原因：

- `waiting_user` 和 `completed` 都需要举手；
- 用户打开 session 后可以清除 attention，但 session 仍可能保持 `completed`；
- 新任务发出后进入 `working`，同时清除旧 attention；
- `source` 可以解释状态由哪个信号产生，方便排查误判。

`completed` 不应在几秒后自动变成 `idle`，否则用户会错过完成通知。建议用户打开对应 session 或点击“知道了”后才清除 attention。

## 7. Agent Adapter

不同 agent 不只是角色皮肤不同，还必须有独立的状态适配器。

```ts
interface AgentAdapter {
  id: "claude-code" | "codex" | "oh-my-pi";
  buildCommand(config: LaunchConfig): SpawnSpec;
  consumeOutput(chunk: Uint8Array): AgentSignal[];
  dispose(): void;
}
```

状态信号按以下优先级处理：

1. agent 提供的结构化 hook、protocol 或 event stream；
2. agent 明确且相对稳定的终端状态信号；
3. 进程状态和 PTY 输入输出；
4. 基于输出活动和静默时间的启发式判断。

不能只通过匹配 TUI 中的 `Thinking...`、`Do you want to proceed?` 等可见文本判断状态。版本、语言和主题变化都会导致误判。

当无法确认状态时，应显示“状态未知”或“仍在运行”，而不是伪造精确状态。

### 7.1 Adapter 应负责的内容

- 默认启动命令和参数；
- 环境变量；
- session 启动与退出信号；
- 工作中、等待用户、完成、失败等状态信号；
- 当前任务摘要的安全提取；
- 权限确认、决策提示等 attention 事件；
- agent 版本差异。

每增加一种 agent，都需要单独验证完整状态转换，不能只换角色图片。

## 8. 角色与动画系统

首版角色采用高分辨率、非像素化的 2D 赛璐璐插画资产，不使用像素 Sprite Sheet 作为基础风格。

建议资源结构：

```text
assets/agents/
  claude/
    character.webp
    states/
      idle.webp
      working.webp
      waiting-user.webp
      completed.webp
      failed.webp
    desk.webp
    props/
    manifest.json
  codex/
    character.webp
    states/
    desk.webp
    props/
    manifest.json
  oh-my-pi/
    character.webp
    states/
    desk.webp
    props/
    manifest.json
```

manifest 描述不同状态对应的资源、帧率、循环方式和角色命中区域：

```json
{
  "baseAspect": "2-2.5-head-seated",
  "animations": {
    "idle": { "asset": "states/idle.webp", "fps": 4, "loop": true },
    "working": { "asset": "states/working.webp", "fps": 8, "loop": true },
    "waiting_user": { "asset": "states/waiting-user.webp", "fps": 6, "loop": true },
    "completed": { "asset": "states/completed.webp", "fps": 5, "loop": false },
    "failed": { "asset": "states/failed.webp", "fps": 5, "loop": true }
  },
  "hitArea": { "x": 0.2, "y": 0.08, "width": 0.6, "height": 0.86 }
}
```

推荐约束：

- 基准比例以批准参考图为准：大头、短躯干、短腿的紧凑坐姿，完整人物约 2～2.5 头身；
- 原始资产至少按最大显示高度的 4 倍制作，再导出透明 WebP/PNG，并在 120～180 px 实际显示高度验证辨识度；
- 轮廓使用深棕、蓝黑等有粗细变化的清晰线条，避免像素锯齿、蜡笔感和软弱无力的公益插画线条；
- 色彩使用明确的大色块和受控赛璐璐阴影，避免纸张水彩纹理、塑料 3D 材质、霓虹电竞吉祥物和通用教育 App 插画；
- 可以吸收 Q 版校园 JRPG 的高层比例、眼神、发型块和图形化线条，但不得复刻具体游戏角色、服装、标志、UI、素材或构图；
- 角色、桌子、手臂、道具和状态特效允许拆层，方便在 Overlay、气泡和 Terminal 顶栏使用不同尺寸；
- 只使用 `transform`、`opacity` 和受控的绘制更新做附加动画，避免触发布局；
- 气泡使用普通 Flutter Widget，保证文本清晰和可访问；
- 角色命中区域不应等于整个透明窗口。

### 8.1 美术风格与座位构图基线

正式风格名暂定为 **Graphic Chibi Classroom JRPG**（图形化 Q 版校园 JRPG）。

批准基线：

- 渲染：高清非像素 2D 赛璐璐插画；大头短身、清晰眼神、成块发型、深色变粗细轮廓和少量受控阴影；
- 比例：以批准参考图的大头紧凑坐姿为准，完整学生约 2～2.5 头身，不使用修长的 3.5 头身人物；
- 座位单元：一个 session 必须作为“学生 + 椅子 + 课桌 + 笔记本电脑”的整体设计，不能只画孤立角色；
- 机位：正面偏高、接近正投影；用户能看到脸、桌面、笔记本 A 面、学生腿和桌腿，但课桌不做明显近大远小；
- 课桌：宽度只比学生身体略宽，桌面、前挡板和两条桌腿均可辨认；
- 笔记本：底座必须平放在可见桌面上，转轴落在桌面，A 面竖立朝向用户；A 面保留大块空白信息区，禁止把电脑放在学生怀里、贴在胸前或悬空；
- 队列：所有座位保持相同尺寸并沿屏幕右侧纵深紧凑重叠；前排学生头部遮住后排学生的部分腿和桌腿，不使用独立卡片、货架式分隔或大段纵向空白；
- 状态动作：举手固定出现在画面左侧；`waiting_user` 和需要注意的 `completed` 状态必须在 120～180 px 高度一眼可读；
- Agent 区分：服装、发型、配饰和 agent 身份细节延后单独设计，不纳入本轮基线。

批准的参考与概念资产：

```text
art/style-baseline/
  approved-character-reference.webp     人物比例、脸型和桌椅关系参考
  approved-waiting-user-reference.webp  左侧举手与笔记本信息面参考
  approved-session-unit.webp            学生、课桌、笔记本和完整腿部单元
  approved-right-column.webp            右侧纵向重叠队列的产品构图
```

这些图片是美术方向基线，不是可直接交付的生产 Sprite。生产资产仍需透明背景、拆层、状态变体、命中区域和实际尺寸验证。

## 9. IPC 与安全边界

Renderer 应启用：

- `nodeIntegration: false`；
- `contextIsolation: true`；
- `sandbox: true`。

preload 只暴露明确的能力：

```ts
interface AI1stDesktopAPI {
  listSessions(): Promise<SessionSummary[]>;
  launchSession(config: LaunchConfig): Promise<SessionSummary>;
  writeSession(sessionId: string, data: string): Promise<void>;
  resizeSession(sessionId: string, cols: number, rows: number): Promise<void>;
  focusSession(sessionId: string): Promise<void>;
  stopSession(sessionId: string): Promise<void>;
  subscribeSessionEvents(
    listener: (event: SessionStatusEvent) => void
  ): () => void;
}
```

Session Manager 与平台 bridge 必须验证：

- session ID 是否存在；
- resize 参数是否在合理范围；
- working directory 是否存在；
- 启动命令是否来自已配置的 agent；
- Flutter UI 层不能通过通用 MethodChannel 调用任意原生方法。

AI coding agent 本身需要访问用户代码和执行命令，因此无法通过简单 sandbox 消除其权限风险。产品应清楚展示 agent 类型、工作目录和启动命令，避免静默启动未知程序。

## 10. 首轮技术验证

在完整 UI 和美术投入前，先完成三个风险验证。

### 10.1 透明窗口与鼠标穿透

验收：

- 角色层透明背景不阻挡 VS Code 的点击和滚动；
- 学生区域可以稳定 hover 和 click；
- hover 气泡出现时不会意外抢焦点；
- 125%、150%、200% DPI 下位置和命中区正确；
- 双显示器及不同缩放比例组合下定位正确；
- 全屏应用、任务栏自动隐藏和显示器切换行为可接受。

Windows 首轮验证已在 `experiments/flutter_overlay_spike` 完成：

- Flutter 3.44.8 可构建并运行 Windows desktop 应用；
- `window_manager` 可创建透明、无边框、始终置顶、右侧贴靠且跳过任务栏的窗口；
- Expanded / Compact 切换、15 个 attention 学生同时显示、压缩间距和角色点击已有 Widget 测试覆盖；
- `window_manager.setIgnoreMouseEvents(true, forward: true)` 的 Windows 实现只设置 `WS_EX_TRANSPARENT`，不会把 mouse move 转发回 Flutter，因此无法用 `MouseRegion` 动态恢复局部交互；
- 验证项目增加了 Flutter MethodChannel 到 Windows runner 的交互区域同步，并用 `SetWindowRgn` 将原生窗口裁剪成交互区域的并集；
- 实际点击验证：透明空白区域把焦点交给底层 VS Code，学生区域把焦点交给 Flutter 角色层；
- 125%/150%/200% DPI、多显示器、macOS、Linux 仍待实机验证。

### 10.2 PTY 与 TUI

验收：

- 启动一个真实 coding agent；
- ANSI 颜色、光标、alternate screen 和键盘输入正常；
- resize 不破坏 TUI；
- Terminal 工作台隐藏后 session 继续运行；
- 再次点击学生时能恢复当前 TUI；
- agent 退出后能获得退出状态，且应用不会残留失效 session。

Windows Terminal Spike 已在 `experiments/flutter_terminal_spike` 完成：

- `pty2` 0.5.3 的 Windows ConPTY 可以启动 Windows PowerShell，双向输出和退出码可读；测试覆盖 UTF-8 中文、ANSI 颜色、resize 和正常退出。
- Oh My Pi `v17.1.8` 可以直接作为 PTY 子进程启动；状态版使用 `--extension omp-status-extension.ts` 加载同进程扩展。实测 `--no-extensions` 会同时抑制显式扩展，因此状态版不再传该参数。
- OMP 不发送标准 `\x1b[?1049h/l` alternate-screen 序列；它使用 `\x1b[?2026h/l` 同步屏幕更新、`3J` 清屏和 `\x1b[?2004h/l` bracketed-paste 生命周期，`xterm` 能正确渲染并在退出时复位。
- OMP 的 `/quit` 输入可以通过 ConPTY 发送并正常退出；自动化测试覆盖 TUI 出现、resize、屏幕序列、退出命令和退出码读取。
- 两个 `PseudoTerminal` 与两个 `Terminal` model 同时存活；工具栏可以切换当前 session，另一个 PTY 不会随切换停止。
- Windows 实机隐藏 Terminal 窗口后，两个 OMP 子进程均保持 `STILL_ACTIVE`；恢复窗口后原 TUI 与状态保持不变。
- 同一时刻只挂载当前 `TerminalView`，切换时复用对应 session 的 terminal model，避免多个桌面文本输入客户端争抢焦点。
- Windows 桌面运行使用 `hardwareKeyboardOnly: true`，绕过 Flutter Windows 文本输入客户端在该验证环境中的 `view ID is null` 异常；硬件键盘事件仍由 xterm 处理。
- 应用退出后两个 OMP 子进程均被终止，没有残留进程；非零 PTY 退出码映射为 `failed`，正常 `/quit` 映射为 `stopped`。

### 10.3 状态识别

验收：

- 用户提交任务后进入 `working`；
- agent 请求权限或决策时进入 `waiting_user`；
- agent 完成任务后进入 `completed` 并保持 attention；
- 用户查看 session 后清除 attention；
- agent 异常退出时进入 `failed` 或 `stopped`；
- 不确定状态会明确标注，不伪装为精确判断。

本轮 OMP 状态验证结果：

- 真实 `omp -p --mode=json` 任务输出了 `agent_start`、`turn_start`、assistant message、`turn_end` 和 `agent_end`；ACP v1 的 `initialize`、`session/new`、`session/prompt`、`session/update` 和 `stopReason` 也已验证。
- JSON 和 ACP 都会启动独立 headless Agent，不能作为交互式 TUI 的同 session sidecar；它们保留为可选 headless 接入方式，不作为首版 OMP TUI 状态源。
- `omp-status-extension.ts` 通过 `--extension` 注入同一个交互式 OMP 进程，监听 `session_start`、`input`、`agent_start`、`turn_start`、tool、approval、`agent_end` 和 `session_shutdown` 事件。
- 扩展将低频 JSONL 状态写入每个 session 独立的 `AI1ST_STATUS_FILE`；Flutter 每 150ms 读取新增记录并更新 `ValueNotifier<OmpSessionState>`，终端字节流不进入 UI 状态模型。
- 实际交互任务已观察到 `idle → working → completed`；交互确认已观察到 `working → waiting_user → idle`，批准路径完成且没有执行有副作用的操作。
- `agent_end` 根据最后一条 assistant message 的 `stopReason` 区分 `completed` 与 provider `failed`；非零进程退出作为独立的 `failed` 兜底。
- `experiments/flutter_terminal_spike/lib/omp_status.dart` 同时解析 extension sidechannel、OMP JSON 和 ACP JSON-RPC，未知事件保持原状态而不伪造精确结论。
- 当前未强制制造真实 provider 错误或真实写工具审批；这两个分支已有结构映射和进程失败测试，后续在集成测试环境中使用可控假 provider / approval handler 验证。

### 10.4 OMP Windows 验证矩阵

| 能力 | 结果 | 状态来源 | 限制 |
| --- | --- | --- | --- |
| Windows ConPTY 启动 | 通过 | `pty2` | Windows 已验证，其他平台未验证 |
| OMP 原生 TUI 渲染 | 通过 | `xterm` VT stream | 仅验证启动页和 prompt，未执行真实文件修改任务 |
| 屏幕更新协议 | 通过 | 实际 VT 序列 | OMP 使用 `?2026` 同步更新，不使用 `?1049` alternate screen |
| `idle → working → completed` | 通过 | 同进程 extension | 用无副作用 prompt 验证 |
| `waiting_user` | 通过 | extension `ctx.ui.confirm` | 内建写工具审批仍未用可控 provider 实测 |
| `completed → stopped` | 通过 | `agent_end` / `session_shutdown` / PTY exit | 正常 `/quit` 已验证 |
| `failed` | 通过 | 非零 PTY exit；`stopReason:error` 映射 | provider 错误分支未强制触发 |
| 窗口隐藏与恢复 | 通过 | Win32 窗口 + 子进程状态 | 角色层 Compact Mode 尚未接入 |
| ACP headless | 通过 | ACP v1 | 独立 session，不作为原生 TUI sidecar |

## 11. 推荐实施顺序

1. 实现右侧角色层、唯一 Terminal 窗口模板及托盘生命周期；
2. 验证透明角色层、鼠标穿透、hover 和 click；
3. 使用 native PTY + native terminal renderer 跑通普通 shell；
4. 跑通一种真实 coding agent 的完整 TUI；
5. 定义状态机和 Agent Adapter 接口；
6. 为第一种 agent 接入可靠状态信号；
7. 使用临时方块角色跑通状态到动画的映射；
8. 接入正式角色 sprite 和气泡；
9. 验证多 session、关闭、退出和异常恢复；
10. 在第一种 agent 稳定后再增加第二种 adapter。

不建议同时接入 Claude Code、Codex 和 Oh My Pi。三个 agent 的状态协议和边界不同，并行实现会掩盖基础状态模型的问题。

## 12. 暂不进入首版的能力

- 自动接管外部终端中的现有 session；
- 云端同步；
- 多人协作；
- 远程 agent；
- 完整历史搜索和审计数据库；
- 插件市场；
- 复杂教室场景和角色寻路；
- 大量粒子或 3D 效果；
- 自动解释 agent 的全部内部推理过程。

## 13. 待讨论的问题

### 13.1 产品边界

1. 已确定跨平台首发，Windows 11 先验证；
2. 已确定 session 必须由 AI 一小启动和托管；
3. 已确定首个完整接入的 agent 为 Oh My Pi；
4. 已确定多个角色可以同时出现在 Expanded Mode，但完整 TUI 同一时间只显示一个 session；
5. 已确定同一个 session 不允许打开多个 TUI 窗口；
6. 已确定主界面关闭操作进入 Compact Mode，不退出应用、不停止 session；

### 13.2 状态语义

1. `completed` 在用户查看后是否转为 `idle`？
2. 权限确认和普通问题是否都使用“举手”，还是需要不同动作？
3. `failed` 是否也需要 attention？
4. 气泡应显示 agent 原始文本、应用生成的摘要，还是两者结合？
5. 已确定多个学生同时需要关注时全部显示，不进行优先级筛选或轮换；

### 13.3 桌面行为

1. Expanded Mode 下是否默认显示全部活跃 session？
2. 已确定 Compact Mode 同时显示所有 attention 学生；数量较多时采用更小的纵向间距，确保全部同时可见；
3. 是否允许用户拖动整列桌子？
4. 全屏游戏、演示或屏幕共享时是否自动进入 Compact Mode？
5. 是否提供“上课 / 放学”总开关快速切换 Expanded 和 Compact Mode？

### 13.4 视觉资产

1. 每种 agent 的差异来自发型、服装、桌面物品，还是完整角色轮廓？
2. agent 品牌色和 logo 可以使用到什么程度？
3. 是否需要男女、肤色和配饰变体？
4. 用户能否为 session 自定义角色或姓名？
5. 视觉方向更偏可爱校园、荒诞幽默还是专业工具？

## 14. 当前推荐决策

在进一步讨论前，本文暂按以下选择继续推演：

- 跨平台首发，Windows 11 先验证；
- Flutter Desktop；
- AI 一小托管 session；
- 单右侧角色层 + 唯一 Terminal 窗口，同一时间只显示一个 session 的 TUI；
- Compact Mode 同时显示所有 attention 学生，不进行优先级筛选或轮换；
- Flutter Widget / CustomPainter + high-resolution layered WebP/PNG assets；正式风格为 Graphic Chibi Classroom JRPG；
- Windows Spike 已确定使用 `pty2` 0.5.3 + `xterm` 4.0.0；macOS/Linux 的 PTY 和终端组件仍待验证。
- 结构化 agent 信号优先，终端文本启发式仅作降级；
- 先完整支持一种 agent；
- 第一个完整接入的 agent：Oh My Pi；
- 已完成角色美术风格对齐，正式资产制作放在第一个端到端 vertical slice 之后。

## 15. 参考资料

- [Flutter 桌面支持](https://docs.flutter.dev/platform-integration/desktop)
- [Flutter 项目与 BSD 3-Clause 许可证](https://github.com/flutter/flutter)
- [window_manager](https://pub.dev/packages/window_manager)
- [window_manager API](https://pub.dev/documentation/window_manager/latest/window_manager/WindowManager-class.html)
- [portable-pty](https://docs.rs/portable-pty/latest/portable_pty/)
- [Oh My Pi 官方仓库](https://github.com/can1357/oh-my-pi)
- [Oh My Pi Extension Authoring](https://raw.githubusercontent.com/can1357/oh-my-pi/main/docs/skills/authoring-extensions.md)
- [Oh My Pi Extensions API 与事件目录](https://github.com/can1357/oh-my-pi/blob/main/docs/extensions.md)
- [Oh My Pi Extension Loading](https://github.com/can1357/oh-my-pi/blob/main/docs/extension-loading.md)
- [Oh My Pi RPC Protocol](https://raw.githubusercontent.com/can1357/oh-my-pi/main/docs/rpc.md)
- [Agent Client Protocol Overview](https://agentclientprotocol.com/protocol/v2/overview)
- [Agent Client Protocol Initialization](https://agentclientprotocol.com/protocol/v1/initialization)
- [Agent Client Protocol Prompt Lifecycle](https://agentclientprotocol.com/protocol/v1/prompt-turn)

### 15.1 OMP 升级核对

当前验证基线为 OMP `17.1.8`。OMP 是外部运行时依赖，升级前必须对照上述官方文档和 release diff，并重新验证以下接口：

1. `--extension` / `--no-extensions` / `--mode=json` / `acp` CLI 语义；
   - 已知版本差异：当前 `main` 分支的 Extension Loading 文档声明 `--no-extensions` 应保留显式 `--extension`；但 Windows 上 OMP `17.1.8` 的自动化复测中，两者同时使用会导致显式扩展不加载。因此本基线不传 `--no-extensions`，升级后必须重新验证该行为。
2. `ExtensionAPI` 的 lifecycle、tool、approval 和 `agent_end.messages` payload；
3. `AI1ST_STATUS_FILE` sidechannel 扩展能否加载并产生完整状态序列；
4. OMP 实际 VT 序列，包括 `?2026`、`?2004`、清屏和退出复位；
5. RPC ready frame、事件名和 ACP capability / `session/update` schema；
6. `flutter test` 完整 OMP 验证矩阵、`flutter analyze` 和 Windows 实机隐藏/恢复检查。

任何事件名、payload、CLI flag 或终端序列发生变化，都必须先更新 `omp-status-extension.ts`、`lib/omp_status.dart`、测试和本节基线，再升级正式应用。
