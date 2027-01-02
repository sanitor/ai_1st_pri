# 切换编排器

Windows、macOS 和 Ubuntu Linux 桌面版共用以下四个来源。实测系统和版本见[兼容性表](../README.zh-CN.md#支持的系统和应用)。

在「设置 → 来源」里打开或关闭教室。首次启动默认使用本机 Orca。每台已配对 Orca 主机可单独开一间，其他来源各一间。每间教室独立刷新和重连，下次启动恢复打开列表。详见[多教室模式](multiple-classrooms.md)。

### 安装检查

设置只检查当前来源。悬停「显示位置」查看已找到的应用、命令行工具或本地索引路径，点击在 Finder 或资源管理器里定位。缺少应用或其内置组件时，「下载桌面版」打开对应官网。安装后点「重新检测」即可刷新。应用自带 Node.js 和原生辅助程序，这些文件缺失时请用「修复安装」重新下载完整的 AI First Pri 安装包。

Windows 同时查询当前用户和系统的 32 位、64 位 App Paths 和卸载记录，并检查常用目录。Codex 还查询商店应用登记和协议处理程序。macOS 通过运行中的应用和系统登记的应用包定位，再检查系统和用户的 Applications 目录。Ubuntu / Linux 扫描 XDG `.desktop` 应用入口与 `xdg-mime` 协议登记，Orca 优先查找 `/opt/Orca/orca-ide` 与 `~/.config/orca/linux-orca-cli-shim` 并明确排除 `/usr/bin/orca` 系统屏幕阅读器；ThinkRail 通过 `/proc/net/tcp` 与 `/proc/<pid>/fd` 核验监听归属。登记路径必须通过文件检查。仅有协议时无法确认安装路径。系统查找结果最多缓存一分钟，打开设置和切换来源都会刷新。路径只保存在当前进程的内存中。

| 来源 | 准备工作 | 点气泡里的「打开会话」 |
| --- | --- | --- |
| [Orca](https://orca.dev/download) | 启动 Orca 并启用 CLI | 重新确认终端对应关系，切换后尝试唤起 Orca 窗口 |
| [本地 Codex](https://chatgpt.com/download/)（实验） | 用 ChatGPT 登录 Codex，在本机创建会话 | 优先尝试打开 Codex 桌面线程，无协议处理程序时复制对应的 `codex resume <id>` 命令 |
| [ThinkRail](https://thinkrail.ai/)（实验） | 启动桌面稳定版 | 前置窗口并尝试定位聊天，无法确认时提示手动选择 |
| [T3 Code](https://t3.codes/download)（实验） | 启动桌面版并在设置中添加项目目录 | 通过 `t3code://threads/` 定位线程 |

Orca 检查内置 CLI 和 PATH。ThinkRail 使用随桌面版安装的 Bun，无须另装全局 Bun。Codex 读取本地会话索引，即使没有桌面版也能显示已有会话。只装了客户端但没有索引时，先在本机创建会话。

AI First Pri 只连接 ThinkRail 桌面进程。插件从本地运行日志提取进程号和动态端口，验证可执行文件路径、窗口和监听端口归属后，才通过应用内置的回环接口读取状态。无须另启 CLI 或浏览器。点击时尝试用 Windows UI Automation 或 macOS 辅助功能 选中工作区和标签，再核对客户端保存的完整会话路径。重名、隐藏面板或不支持的界面语言可能需要手动选择。当前适配中英文界面和默认安装路径。

T3 Code 0.1.17 列表没有已读回执。首次加载和断线重连时，历史完成项保持空闲。连续观察期间，同一会话从工作或等待转为完成，或者两次刷新间出现新的已完成轮次，才点亮灯泡。「我看过了」只在本机生效。

已验证 Windows 桌面版 T3 Code 0.1.17。先在 T3 Code 中打开项目，再在教室设置里点「添加目录」。可逐个添加，点击目录名切换，用减号移除当前目录的监控，原项目保持不变。会查找 PATH、用户常用安装目录、npm 全局安装和桌面版自带 CLI。只安装桌面版时请先启动一次。跳转仅用桌面协议，不再请求浏览器服务。

### 本地 Codex

从启动进程的 `CODEX_HOME` 或用户目录下的 `.codex` 读取 SQLite 索引。按项目 ID 或工作目录分组，排除已归档线程、子代理和空白草稿。插件不检查登录方式，不读取账号凭据，也不查询云任务。共享同一目录的账号会看到相同的本地索引。打开摘录后，列表刷新只读取标题和状态。悬停或复核文件时才读取目标会话最近一次明确标记为最终回复的 Agent 文本。按线程、轮次和消息 ID 匹配，旧索引不支持时回退到标题。

状态来自最近一轮的持久化记录。处理中显示写字，正常完成且有未读标记显示成功，失败和中断显示出错。旧会话缺少轮次记录时显示空闲。索引不能可靠区分运行和等待确认，进程异常退出后也可能留下过期状态。桌面协议无法打开时，点击会覆盖剪贴板，应用不会自行执行恢复命令。

## 版本校验

macOS 从应用目录或 PATH 查找 Orca，收到定位回执后请求系统重新打开运行中的 Orca。T3 Code 支持 t3 命令和桌面版内置 CLI。ThinkRail 验证稳定版应用标识、包内 bun 路径和监听端口。未授予辅助功能权限时仍可读取状态并尝试前置应用，聊天需手动选择。Codex 通过系统查询 codex 协议处理程序。所有来源均不主动请求辅助功能授权。

Apple Silicon 验证覆盖 Orca 真实轮询和窗口前置、T3 Code 0.1.17 的本地线程与目标链接、ThinkRail 0.5.0 桌面端空列表以及本地 Codex 索引。跨会话跳转、最小化恢复和 ThinkRail 控件定位仍需完整实机验收。

本地 Codex 使用数据库结构检测，索引缺失或结构不兼容时提示并重试。其他来源的当前基准为 Orca 1.4.232、ThinkRail 0.5.0 和 T3 Code CLI 0.1.17。主版本不同会显示错误并阻止读取与跳转。次版本不同会显示警告，仍可使用。补丁版差异不影响使用。无法识别版本时暂停连接并重试。切换来源或恢复兼容后，旧提示自动清除。

## 插件接口

[设置](../apps/desktop/classroom/classroom_controls.gd)和[轮询器](../apps/desktop/classroom/session_feed.gd)共用[来源清单](../apps/desktop/sources/catalog.json)。一个来源对应一个随包发布的受信任插件。配置文件只保存来源 ID 和目录，不能指定脚本或命令。演示模式不会运行插件。

1. 在清单登记稳定的 id、label、协议参考版本 version 和 help。必填 actions 列出允许展示的请求类型。只读来源填空数组。可选 experimental 和 folders 分别控制实验标识与目录选择。补充 help 的英文翻译。
2. 在 `apps/desktop/sources/<id>/index.cjs` 导出 `create({spec, options, signal, checkVersion})`。实现异步 `snapshot(summaries)` 和 `focus(id, revision)`，可选 `close()`。读取前校验版本，支持 AbortSignal，出错时抛异常。无会话返回空数组。
3. 使用[共享转换](../apps/desktop/sources/shared.cjs)隔离项目和成员身份。Orca 沿用旧键。每行包含 id、projectId、projectName、workspace、agent、mode、linked、attention、canFocus、revision。mode 限 idle、write、wait、done、error。只有用户打开摘录时才传最近回复 reply，缺少回复时改传任务摘要 summary。Orca 使用 lastAssistantMessage，T3 Code 和 ThinkRail 仅在列表提供该字段时显示回复。点击后重新读取并核对目标，再返回已验证的链接或原生定位结果。
4. 支持写入的插件实现 `answer(input)`。清单里的 `question`、`input`、`follow` 分别表示选择、文本答题和完成后追加。Orca 还有 `expand`、`queued`（展开和回答异步问题）、`queue`（排队补充）、`create`（受限的一次性创建文件决策）。宿主过滤未声明的提示，桌面提交前复核类型与 token，插件再次核对来源的当前请求和参数。声明不代表当前会话一定可答。
5. 在[插件测试](../apps/desktop/tests/sources.test.cjs)中覆盖协议错误、取消、目标变化和隐私边界。执行 `python verify_classroom.py`。打包脚本自动复制插件目录，并在解压后逐个检查入口。

[宿主](../apps/desktop/sources/host.cjs)每个请求运行一个 Node 子进程，通过标准输入输出交换一行 JSON。成功后 2.5 秒刷新，离线后 5 秒重试。切换会取消旧请求、作废排队点击并清空旧画面。桌面链接只在点击复核后交给主线程。T3 Code 多目录查询有任一失败时保留上次完整快照并禁止跳转。

## Microsoft Copilot 桌面版预研

**低优先级 · 2026-12-21 · 仅完成文档调研，尚未实机验证或接入。** 范围为 [Microsoft Copilot 独立桌面应用](https://copilot.com/zh-hans/download)中的 Cowork 任务，不包括 GitHub Copilot、CLI 或编辑器扩展。

[微软 Cowork 常见问题](https://learn.microsoft.com/en-us/copilot/cowork/cowork-faq)列出了「最近」任务列表的四种筛选状态。初步设想每个任务对应一个小人。

| Cowork 状态 | 拟用动作 |
| --- | --- |
| In progress | 写作业 |
| Needs your input | 抬头冒问号 |
| Completed | 举笔亮灯 |
| Failed | 烦恼 |

界面能按状态筛选，但尚未找到供第三方实时列举这些任务的公开接口。[企业交互历史导出 API](https://learn.microsoft.com/en-us/microsoft-365/copilot/extensibility/api/ai-services/interaction-export/aiinteractionhistory-getallenterpriseinteractions)要求应用权限 `AiEnterpriseInteraction.Read.All`，不支持用户委托授权，不适合作为默认接入方式。

后续实机预研按以下顺序进行。

1. 确认目标账号和客户端版本能使用 Cowork。优先核对官方接口，再评估用户授权的本地只读数据能否提供任务标识、项目归属和状态变化。
2. 验证能否区分已读和未读。没有可靠标记时只显示完成。仅在用户开启摘录后尝试读取最近回复。
3. 验证点击能否回到原任务，以及窗口最小化后的恢复行为。若依赖辅助功能，单独评估权限和 [Mac App Store 沙盒限制](mac-app-store.md)。

## 2026-12-20 Windows x64 · 桌面验证

- Windows 解压包连接 Orca 1.4.314。在移除 Orca 终端专用环境变量后，首次读取模拟离线，恢复插件后自动重新读取。重新运行也取得两次快照。
- T3 Code 0.1.17 桌面端和 npm CLI 分别读取同一个临时项目的空闲线程。用 Godot 窗口内的点击事件触发定位，确认 T3 桌面窗口标题切换到目标项目与线程。没有发送模型请求。运行、等待与中断由模拟数据覆盖。
- ThinkRail Windows 桌面版 0.5.0 实测通过内置进程读取会话，在同一工作区的两个空会话之间切换，核对客户端记录的路径。早期 CLI 浏览器服务已从 3D 版移除。
- ChatGPT Windows 26.1215.5372.0 注册了 codex 协议。打包版识别到 6 个本地会话，点击当前线程后在 ChatGPT 的 Codex 界面中核对了对话内容。未安装时另行核对了恢复命令的目标 ID。

## 历史记录 · v0.4.0 及更早版本的适配器验证

- [SessionAdapter](../apps/legacy/lib/session.dart) 约定读取快照、定位会话和释放资源。新增适配器在 [createSource](../apps/legacy/lib/sources.dart) 注册。项目及成员身份使用来源和实例区分，Orca 保留原有存储键。
- [SessionFeed](../apps/legacy/lib/session_feed.dart) 只管理一个实例，成功后间隔 2.5 秒重读，失败后间隔 5 秒重试。切换和休眠会关闭连接、停止本应用拉起的查询命令并作废过期结果。唤醒时重新加载。定位会话前由适配器复核目标。
- ThinkRail 按 [WebSocket 协议](https://github.com/JetBrains/thinkrail/blob/4839f5bf675f13db0381992203ce57e39470a806/packages/contracts/src/wsProtocol.ts) 读取 server.welcome、session.stateList 和 workspace.list。状态见 [SessionState](https://github.com/JetBrains/thinkrail/blob/4839f5bf675f13db0381992203ce57e39470a806/packages/contracts/src/piProtocol.ts)。
- T3 Code 按 [CLI](https://github.com/pingdotgg/t3code/blob/44f7594e0e3f2c84ece9b60102dfe116aa9cffba/apps/server/src/cli/thread.ts) 调用 `t3 thread list --project <目录> --json`。仅接受与线程 ID 一致的 [T3 线程链接](https://github.com/pingdotgg/t3code/blob/44f7594e0e3f2c84ece9b60102dfe116aa9cffba/packages/shared/src/threadLinks.ts)。等待输入优先于运行状态，跳过已归档和子代理线程。
- [适配器测试](../apps/legacy/test/sources_test.dart) 使用本机临时 WebSocket 服务和模拟 CLI。[界面测试](../apps/legacy/test/classroom_test.dart) 覆盖快速切换、配置恢复、目录选择、外观隔离、语言切换及休眠恢复。

## 2026-12-17 macOS 实机记录

在 Apple Silicon Mac 上运行本机 Orca 和两个经过官方 SHA-256 校验的 CLI 发行包。ThinkRail 和 T3 Code 使用临时 HOME、测试仓库及本地模型响应服务。浏览器使用 Chromium 打开适配器复核后输出的链接。没有使用付费模型或真实用户项目来生成测试回复。

| 版本 | 实测结果 |
| --- | --- |
| Orca 1.4.232 | 8 个项目、11 个会话、10 个可定位终端。聚焦当前会话成功，原生唤起检查确认窗口可见。真实回执位于 result.focus，已兼容旧格式。 |
| [ThinkRail 0.5.0](https://github.com/JetBrains/thinkrail/releases/tag/v0.5.0) | 默认服务只监听 IPv6。一个项目两条会话，观察到工作中、完成未读和已读。聊天链接显示对应任务与回复。打开其中一条后，另一条仍未读。重启服务后自动恢复两条。 |
| [T3 Code 0.1.16](https://github.com/pingdotgg/t3code/releases/tag/v0.1.16) | 一个项目一条 Codex 线程。观察到运行和完成，未读未知。配对本机浏览器后通过适配器生成的链接查看原线程和回复。重启服务后自动恢复一条。 |

Flutter 实机测试通过设置面板按 Orca → ThinkRail → T3 Code → Orca 切换，核对适配器释放和实际桌牌。独立运行 SessionFeed 经五次切换后检查来源及会话身份。未主动退出用户正在使用的 Orca，未强制系统休眠。ThinkRail 与 T3 Code 的桌面专用模式、非默认端口及 T3 云端账号跳转未覆盖。本次使用浏览器直接验证链接，未验证 macOS 默认浏览器的配对情况。

### 重跑只读切换检查

三项服务均已运行、各有可见会话、T3 项目已添加时，在 Flutter 工程目录执行以下命令。该测试不会主动创建线程、跳转或修改应用设置。离线单元测试不会执行它。

```sh
AI1_T3_PROJECT="/absolute/path/to/a/t3/project" flutter test --no-pub integration/switch_test.dart
```


## 2026-12-17 Windows x64 实机记录

使用 Flutter 3.44.8、Orca 1.4.232 和经 GitHub Release SHA-256 校验的 ThinkRail 0.5.0、T3 Code 0.1.16 Windows CLI。两个实验服务使用独立数据目录、临时项目和空会话，无需向模型发送消息。

- `integration/switch_test.dart` 通过 Orca → ThinkRail → T3 Code → Orca 的界面切换，检查了桌牌和旧适配器释放。
- Orca 确认了本项目的终端切换。ThinkRail 和 T3 Code 经适配器重新校验后，目标本地地址均返回 HTTP 200。该项用 HTTP 检查替代默认浏览器启动，未覆盖浏览器配对和页面内定位。
- 混合 DPI 多屏、系统休眠以及长时间运行仍需验证。
