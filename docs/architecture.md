# AI First Pri 桌面软件架构

本文描述 [apps/desktop](../apps/desktop/) 的 3D 桌面应用。运行方式见[开发说明](../apps/desktop/README.md)，设计演进和旧版 Flutter 方案见[技术方案](technical-design.md)。文中的源码路径以 `apps/desktop/` 为基准。

## 系统边界

用户选择一个会话来源。应用定期读取该来源的本地状态，按项目把会话排成一列学生。悬停查看信息，点击学生返回对应的外部应用。实际 Agent 的执行、授权和会话生命周期由来源应用管理。应用无需常驻的本地 HTTP 服务。[气泡操作](orca-questions.md)默认开启，只有明确提交才会发送。用户可以在支持的会话里提交答案、发送短消息，或处理有限的单次文件授权。

```mermaid
flowchart LR
    W["Windows 启动器"] --> G
    M["macOS 启动器"] --> G
    subgraph Godot["Godot 进程"]
        G["study.gd 场景入口"] --> L["classroom_live.gd 教室控制器"]
        L <--> F["session_feed.gd 后台请求"]
        L --> P["project_rows.gd 项目与座位"]
        P <--> C[("用户偏好")]
        P --> R["角色、桌牌、动作"]
        L --> R
        L <--> O["桌面窗口、气泡、设置"]
    end
    F <-->|"标准输入输出 JSON"| N["Node.js 单次请求"]
    N <--> A["当前来源插件"]
    A <-->|"CLI、本地服务或索引"| S["外部应用与本地会话"]
    A --> H["平台窗口助手"]
    H --> S
    L -->|"用户点击后打开链接"| S
    L -->|"复核后打开本地文件"| V["系统默认查看器"]
    B[("随包模型与材质")] --> R
```

### 软件栈

| 层次 | 技术和职责 |
| --- | --- |
| 桌面运行时 | Godot 4.5.1 Standard、GDScript、Mobile 渲染管线和自定义着色器。Windows x64 默认使用 Direct3D 12，支持手动切换至 Vulkan，Linux x64 使用 Vulkan，macOS 14+ Apple Silicon 使用 Metal |
| 启动与系统集成 | Windows 用 C# 启动器和窗口助手，macOS 用 Objective-C 启动器与 Swift 助手，Linux 用 POSIX Shell 启动器、纯 Node 系统集成（`sources/linux.cjs`）和可选 GNOME Shell 扩展。三端共用 Godot 场景和插件协议 |
| 数据接入 | 随包 Node.js 24 运行 CommonJS 插件。按来源使用子进程、回环 WebSocket 或内置 SQLite |
| 离线构建 | Python、NumPy、Embreex 生成几何与遮蔽数据。Node.js 和 meshoptimizer 生成不同精度的模型。预览动画使用 img2webp |
| 测试与交付 | Node 内置测试框架、Godot 无界面检查及真实窗口回放。GitHub Actions 构建 Windows、macOS、Linux 发行包及 Velopack 更新产物 |

## 从启动到第一帧

1. [Windows 启动器](../apps/desktop/windows/Launcher.cs)从解压目录寻找 `runtime`，选择显示适配器后启动 Godot。[macOS 启动器](../apps/desktop/macos/Launcher.m)定位应用包内的引擎和资源，用 `execl` 进入 Godot。两端都把内置 Node 路径传给实时模式。源码运行由 [run.py](../apps/desktop/run.py) 准备模型和启动参数。
2. [study.gd](../apps/desktop/study.gd) 是 `SceneTree` 入口。[多教室管理器](multiple-classrooms.md)按来源与主机创建原生窗口。[StudyView](../apps/desktop/classroom/study_view.gd) 共享模型和纹理图集，为每个教室单独创建相机、灯光和材质，驱动姿势与渲染。发布版使用项目模式、透视相机、实时 SSAO、自动 LOD 和异步命中测试。
3. [classroom_live.gd](../apps/desktop/classroom/classroom_live.gd) 创建控制器，恢复来源、缩放、语言和筛选，安排首次轮询。源码参数 `--orca` 是历史沿用的实时入口名，实际来源取决于设置。离线演示从 [classroom_demo.gd](../apps/desktop/classroom/classroom_demo.gd) 生成虚构会话，跳过真实来源和用户配置写入。

## 会话、交互和异常

### 一次轮询

```mermaid
sequenceDiagram
    participant UI as 教室主线程
    participant F as SessionFeed 工作线程
    participant N as Node 宿主
    participant S as 当前来源
    UI->>F: 请求快照并记录当前代次
    F->>N: 启动子进程，写入一行 JSON
    N->>S: snapshot，按设置选择是否取摘录
    S-->>N: 座位及状态
    N-->>F: 一行结果，随后退出
    F->>F: 回收子进程
    F-->>UI: 返回结果
    alt 代次已变化
        UI->>UI: 丢弃过期结果
    else 快照有效
        UI->>UI: 重排座位，2.5 秒后再轮询
    else 请求失败
        UI->>UI: 保留旧座位，标离线，5 秒后重试
    end
```

每间教室的 [SessionFeed](../apps/desktop/classroom/session_feed.gd) 同时只运行一个工作线程。每个快照或定位请求单独启动一次 [host.cjs](../apps/desktop/sources/host.cjs)。主线程逐帧检查完成情况，工作线程负责管道读写。请求上限为 25 秒，响应上限为 16 MiB。收到完整回复后仍须等待并回收 Node。取消、超时或超限时，若进程仍存活则发送取消行，宿主通过 AbortController 通知插件。等待退出的宽限期为 250 毫秒，超时则强制终止。退出应用时会使旧代次失效并等待线程结束。

切换来源会清空旧座位、动画缓存、摘录和待定位目标，重新加载所选来源。旧请求即使稍后返回也不能覆盖新画面。这与同一来源暂时断线时保留座位的行为不同。

### 插件与座位协议

[来源清单](../apps/desktop/sources/catalog.json)限定可加载的随包插件。宿主只向 Godot 提交视图需要的字段，校验必填标识、模式和重复会话。来源版本规则与完整接口见[插件文档](orchestrators.md)。

| 来源 | 快照输入 | 点击后的定位路径 |
| --- | --- | --- |
| [Orca](../apps/desktop/sources/orca/) | CLI 工作区和终端列表 | 重新解析终端，校验切换回执，调用平台助手前置窗口 |
| [T3 Code](../apps/desktop/sources/t3code/) | 在已添加目录调用 CLI | 校验线程链接，交由系统打开 `t3code://` |
| [ThinkRail](../apps/desktop/sources/thinkrail/) | 从运行日志发现桌面进程，核实端口归属后连接本机 WebSocket | 前置窗口并尝试选中聊天，无法精确定位时提示手动选择 |
| [本地 Codex](../apps/desktop/sources/codex/) | 本地 SQLite 会话索引 | 打开桌面线程，缺少协议处理程序时复制恢复命令 |

- **身份与分组**由 `projectId` 和 `id` 决定，显示用的 `projectName`、`workspace`、`agent` 可以重名。共享适配器用来源和稳定标识派生键，Orca 保留旧键以兼容已有造型。
- **动作与交互**分别由 `mode` 和 `linked`、`attention`、`canFocus` 表达。写字、抬头冒问号、举笔、托腮、出错对应 `write / wait / done / idle / error`。有已读信息时区分未读完成和已读空闲。来源断开或单个座位未连接时，渲染层覆盖为趴桌睡眠，保留上次任务状态。能显示状态的会话不一定能精确跳转。
- **摘录**默认开启。开启后，[摘录提取器](../apps/desktop/sources/seat_summary.cjs)优先选最近回复，缺失时回退到任务摘要。关闭后清除显示内容，回复正文不写入偏好文件。

### 从座位到点击

[本机待办](../apps/desktop/classroom/attention.gd) 在项目分组前计算需要关注的成员。来源提供的 `eventId` 用于区分新结果，定位用的 `revision` 独立保留。Orca 使用会话与状态起始时间，本地 Codex 使用会话与轮次序号。在缺少结果标识时，仅使用内存中的状态和摘录指纹，观察中断即清除。本机已读仅改变桌面姿态、人数和筛选结果。左右箭头只遍历等待答复的成员，到达首尾后禁用相应方向。目标项目的主桌在该成员等待期间保留其位置，结束等待后恢复默认优先级。点击操作时再次检查成员及待办标识。

[project_rows.gd](../apps/desktop/classroom/project_rows.gd) 按项目分组，依次优先展示需要关注、工作中、其他已连接和未连接的成员。点击小人展开，选择成员后收起。手动选择按项目保留到成员离开或切换来源，等待队列的切换可临时覆盖选择。项目和成员分别分页。缩放、显示器工作区或成员变化会触发布局更新。

[透明窗口控制器](../apps/desktop/overlay/windows_overlay.gd) 由两端共用。它管理主屏右侧的窗口位置、DPI、缩放和透明区域穿透。教室控制器在渲染后记录座位身份，点击按最近显示的画面命中。悬停气泡和桌牌字号跟随系统缩放，独立于小人缩放。

点击气泡的「打开会话」会排队一次 `focus` 请求。轮询器发送前重新核对会话 ID、连接状态、定位能力和 `revision`。插件负责复核外部目标。需要打开链接或写剪贴板时，主线程处理返回值。失效目标不会自动改为同一位置的新成员。

### 从悬停到提交

`session_feed.gd` 将停留超过 250 毫秒的目标 ID 传给当前适配器。开启摘录时，气泡用 `conversation` 作为显示名称，路由仍使用原始会话标识。正文按回复、用户输入或摘要标注来源。表格使用原生 RichTextLabel 单元格，正文不解释 BBCode。

`artifacts.cjs` 从原始 AI 回复解析项目内允许预览的文件和 Markdown HTTPS 图片链接。气泡仅接收相对名称或域名与文件名、链接类型和标识。悬停不访问图片服务器。点击后通过单独的 `artifact` 请求重新核对会话及文件或网址，校验通过才交由主线程调用 `OS.shell_open`。

开启交互后，适配器可返回 `prompt`，其中包含请求类别、可显示信息和校验标识。气泡按下和松开时核对成员、事件和按钮，切换请求时清空选择与草稿。提交的 `answer` 携带成员 ID、标识、选项下标或短文本。桥接进程重新定位来源，按能力执行操作。发送失败或取消均不自动补发。

- Orca 通过 `terminal read --screen` 核对当前画面。`menu.cjs` 识别选择题，`interaction.cjs` 核对自填、空输入框和单次新建文件确认，`questions.cjs` 每一步重验目标后才调用 `terminal send`。两次 CLI 调用之间存在竞态。
- ThinkRail 在核验本机端口后按对话框 ID、工具调用 ID 或成功结果 ID 复核，提交后检查请求退出或跟进回执。
- T3 Code 为悬停的已完成线程调用 `thread show`，核对最近一轮与待答数量。跟进文本经标准输入交给 `thread send`。检查与发送之间若出现新题，CLI 仍可能把消息当成答案。
- 本地 Codex 始终以只读方式读取索引，不写入会话。

## 软件更新

[更新管理器](../apps/desktop/classroom/updates.gd) 负责调度与界面状态，独立工作进程获取 GitHub 公开发布列表、验证签名并下载。只有用户主动选择重启更新时，才将已核验的包交给 Velopack。此链路与会话桥接隔离，当前复用 Node.js 可执行文件。协议、网络行为、缓存、密钥和平台边界见 [M9 自动更新](desktop-updates.md)。

## 状态保存与隐私

项目模式使用 Godot `ConfigFile` 保存到 `user://orca-appearance.cfg`。文件名沿用早期 Orca 版本，四个来源共用。首次遇到未配置的项目和成员时，随机生成并保存项目制服和个人初始造型。手工编辑优先于初始值。

| 配置分区 | 保存内容 |
| --- | --- |
| `attention_<来源>` | 本机已读的会话及结果标识，不含正文或选项 |
| `classroom` | 当前来源、语言、逻辑高度、关注筛选、悬停摘录开关、按来源保存的气泡操作开关、设置页、外观子页和侧栏展开状态 |
| 来源 ID | 该来源所需的目录列表，例如 T3 Code 的本地路径 |
| `uniforms`、`uniform_cuts`、`projects` | 按项目保存三件衣物的颜色和款式索引。缺少款式时从旧的 `projects` 或上衣颜色恢复领型，默认直筒裤和系带鞋。套装只覆盖展示时的裤型和颜色，保留用户上次的散搭选择 |
| `portraits`、`initial_portraits`、`seats` | 手工造型、随机初始造型及旧版预设 |

成员造型分别保存眼镜、发饰、耳机和口罩的款式与色号。款式 0 表示摘下，保留色号。读取旧配置时，`render/portrait.gd` 把 `flower` 和 `phones` 的 1 到 5 映射到小花和包耳式的第 1 到 5 种颜色，已有新字段优先。只在保存造型时写入新格式。编辑器和桌面共用 `render/hair.gd` 与 `render/headwear.gd` 构建的网格，按款式与头梁尺寸缓存，颜色由每个实例的材质控制。

配置可能包含本地目录。分享问题样例时使用模拟数据，避免上传真实配置、会话索引或带任务摘录的桌面截图。

## 素材与发布

[建模工具](../apps/desktop/tools/README.md)生成高精度 `dense.bin` 和带法线、遮蔽数据的图集。减面脚本保留 UV，生成三档网格。发布版只带 `lod5000.bin` 和 `lod15000.bin`。Godot 从 `generated/models/` 读取 CLAY 格式，复用首个模型的图集。座位高度降至 135 像素或以下切到低档，升至 155 或以上切回高档，中间维持原档，避免反复切换。

[角色骨架](../apps/desktop/render/student_rig.gd)提供关节变换，场景入口驱动姿势和动作混合。[角色材质](../apps/desktop/render/clay.gdshader)结合造型参数、图集与光照，[SSAO](../apps/desktop/render/ssao.gdshader)补充当前姿势的遮蔽。[设置窗口](../apps/desktop/classroom/classroom_controls.gd)使用左侧导航和右侧详情。切换到「外观 → 成员」时按需创建[造型编辑器](../apps/desktop/overlay/portrait_editor.gd)，并复用同一窗口和预览场景。未保存的草稿按成员 ID 在内存中隔离，关闭设置或切换来源时清除。

[共享打包清单](../scripts/desktop_runtime.py)保留运行时目录结构。平台脚本另加启动器、系统助手、引擎、Node 和许可证。测试回放、建模脚本、历史渲染及高精度模型不随包发布。改动资源路径时同时验证源码启动和解包后的运行时。CI 与发布步骤见[打包与发布](releasing.md)。

## 修改后如何验证

在 `apps/desktop` 执行 `python verify_classroom.py`。它覆盖 Node 插件、Godot 单元测试、离线窗口回放、模拟来源联调及角色检查。macOS 另检查连续请求和取消后的子进程回收。演示和回放覆盖可重复的模拟场景，跨应用跳转与平台权限仍需要对应客户端实测。
