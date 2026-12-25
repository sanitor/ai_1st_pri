# Orca 桌面答题与跟进消息实验

2026-12-24 在 macOS、Orca 1.4.319 上验证。结论只适用于该版本的本地 CLI。脚本独立于桌面程序，应用不会自动运行实验。

## M8.9 至 M8.15 的隔离回放

在 macOS、Orca 1.4.319 下，用 [interaction_replay.py](interaction_replay.py) 调用正式桌面桥。临时项目和测试模型都在本机。CLI 调用经过进程组和终端白名单核验，不使用个人项目或账号。运行命令见[气泡操作](../../docs/orca-questions.md)。

| 场景 | 实测结果 |
| --- | --- |
| 同一工作树中两个 Codex 同时等待，先在原生界面答复第一个 | 再提交旧气泡时没有按键发出，第二个问题不变 |
| 三种客户端自填「保留透明 WEBP」 | Codex 收到备注，另外两个客户端收到自填答案 |
| 三种客户端完成后跟进，再点旧气泡 | 回环服务收到第二轮请求，过期操作被拒绝 |
| Claude Code 新建测试文本 | 单次允许后文件内容吻合，拒绝后显示拒绝回执且文件不存在 |
| OpenCode 新建测试文本 | 状态来自 prompt-text，纯文本画面无法确认激活选项，保留原应用处理 |

拒绝写入后 Orca 的等待钩子有时仍保持原样，必须核对 Claude Code 的拒绝回执及文件状态。输入时 Claude Code 可能临时收起底部状态栏，只有编辑框结构与 draft 逐字匹配才继续。终端屏幕不能证明输入与目标原子绑定。Windows 尚缺实机记录，其他来源见[桌面交互验收](../../docs/desktop-actions.md)。

## M8.7 至 M8.8 的 Orca 终端通道

三个客户端共用同一组 Orca CLI 操作。不同的只有菜单布局识别和按键顺序。实验开关及使用限制见[终端答题](../../docs/orca-questions.md)。MCP 实验已经移到 [mcp](mcp/README.md)，不参与桌面答题。

在仓库根目录执行以下命令。脚本驱动正式 host.dispatch，所有 Orca 操作经过隔离服务进程组校验。只允许读写本次测试创建的目标终端。模拟模型核对回复，原窗口显示结果后再重放过期点击，验证没有第二次提交。

```sh
node --test apps/desktop/tests/questions.test.cjs
python3 experiments/orca_actions/native_replay.py
python3 experiments/orca_actions/native_replay.py --multi
python3 experiments/orca_actions/native_replay.py --wrapped
python3 experiments/orca_actions/native_replay.py --multi --wrapped
```

在隔离 Orca 1.4.319 上，三种客户端的单选、Claude Code 和 OpenCode 的多选均验证了终端回复和过期点击拒绝。加 `--wrapped` 的五组长说明也全部通过，包括逐字核对选项、提交与拒绝过期点击。三个客户端会自行排版，`tailRows.wrapped` 仍为 false。Claude Code 单选说明缩进 5 格，多选为 2 格。Codex 在一次较晚读屏时未匹配到问题，等待 40 秒复测未复现，原因未确定。回放允许等待菜单和 hook 就绪，绝不重试答题。

使用 `--interactive` 手动选择。需要 macOS、Orca CLI、项目 Godot、Node、Python 3 和测试客户端。启动临时 Orca 时可能需要下载它自己的运行时。CLI 返回的等待钩子要能匹配唯一可写的活动终端。菜单之外的输出没有发送权限。用户确认后才会发送菜单按键。因为读写不具备原子性，任何异常都应回原窗口确认。以下内容按研发阶段记录。

## 复跑

在仓库根目录执行。前两项使用 Node，最后一项需要 macOS、Python 3、Git 和 PATH 中的 Orca CLI。

```sh
node --test experiments/orca_actions/test.cjs
node experiments/orca_actions/coverage.cjs
python3 experiments/orca_actions/gates.py
```

- 单元测试只用虚构记录。覆盖终端和聊天区分、同一会话多处打开、会话替换、更新时间变化、截断列表、缺失终端映射。
- 覆盖率检查只读本机 Orca。查询 agent list、worktree ps、terminal list，遇到聊天会话才调用 agent show。返回的会话字段仅在进程内处理，标准输出只有计数。不要从另一个工作区的匹配标题推断会话身份。
- 决策门测试在临时 HOME 和独立 ORCA_USER_DATA_PATH 启动 orcad，只绑定回环地址。每次操作前核对服务进程组。脚本创建临时仓库和两个只运行 sleep 的测试终端，使用虚构问题，结束时关闭终端和服务，清理临时目录。不会启动模型。此项会在隔离实例中写入实验数据，不能改成在日常实例上执行。

## M8.2 决策门

| 实验 | 1.4.319 实测 |
| --- | --- |
| 在测试终端创建 Run、任务和决策门 | 指定 Run 可以读取待答记录。返回 gate ID、Run ID、任务 ID、问题和 JSON 字符串形式的选项 |
| 查看 worktree ps | 没有任何 Agent 记录时也能存在待答决策门。任务记录中的创建者只标识创建者，不能证明谁在等回答 |
| 独立进程直接答复 | 返回 no_active_sender_terminal，问题仍待答 |
| 同一工作树内另一未绑定终端答复 | 返回 run_required，问题仍待答 |
| 创建任务的测试终端答复 | 回执包含原 gate ID、resolved 和确切答复。待答列表移除该项。对同一个 ID 提交不同答案返回 answer_conflict |
| 另建决策门，提交选项之外的文本 | 接受。选项列表本身不能证明单选、必填或审批语义 |

客户端不能借用其他窗格的 `--from`。现有 Agent 的 waiting 和 blocked 没有可验证的题目关联。保留原应用跳转。将来接入需要用户身份可用的答题接口、明确的会话与问题关联、题型、候选值和回执。应用应先核对题目版本和合法答案，再提交一次。即使决策门已解决，也要等状态刷新后再切换动作。

## M8.3 跟进消息

本机只读抽样共 9 个终端 Agent，其中 6 个有 Session ID，聊天会话为 0。这里只记录数量，不记录会话、项目、路径或消息内容。

- `agent send` 的本机帮助限定为聊天会话。Session ID 也可以属于终端。等待回答、工作中、同一 ID 多处打开、状态或目标变更都不计入跟进候选。聊天会话在清空对话后可能复用 ID，单独比较 ID 不够。
- `followUpCandidate` 表示列表和详情都指向同一处已完成的聊天。`linkedCandidates` 还要求桌面现有的终端座位映射能唯一对应。两个数字都不能证明可以发送。当前没有成功投递真实聊天的测试证据。
- 隔离实例中，独立进程向第二个测试终端调用 `orchestration send` 返回 `no_active_sender_terminal`。缺乏合法调用者时不能用它代替用户跟进。
- `terminal send` 和插件的 `terminal.sendText` 都是终端输入，不能约束接收者为目标会话或目标问题。桌面程序不通过该接口发送跟进消息。M8.7 仅允许用户提交已识别菜单。
- 将来单独适配原生聊天座位时，需要在独立聊天测试中验证清空对话、并发新轮次和超时恢复。按本机 CLI 帮助，发送回执只说明已接收，后续可用 agent wait 按请求 ID 跟踪。未知结果不自动重发。

## 跨 Agent 路线验证

2026-12-24，在同一版本 Orca 中又验证了三条独立路线。以下为早期隔离验证记录。优先保持 Orca 的现有启动方式和桌面座位映射。

| 路线 | 实机证据 | 剩余限制 |
| --- | --- | --- |
| 本地 stdio MCP 工具 | Codex 0.177.4、Claude Code 2.1.201 和 OpenCode 1.16.2 在三个不同的 Orca 终端中都完成 initialize 和 tools/list。每个工具进程收到的 ORCA_TERMINAL_HANDLE 都匹配自己的终端。Codex 还完成一次测试工具调用并取回结果 | 需在相应客户端配置工具，Agent 要主动调用。不能自动接管内置提问、权限审批、已挂起的工具或任意后续消息。Claude Code 与 OpenCode 尚未验证工具调用和返回 |
| 终端画面与用户按键 | 同一工作树中启动两个自建菜单，通过 terminal read --screen 得到画面。单独下移一个菜单的光标、重新读屏、单独确认，另一菜单保持原样 | 已继续验证三个真实客户端，见下文。读取与按键之间界面可以变化，终端句柄也不代表问题 ID。不能保证输入落在预期的题目上 |
| Codex App Server | 在一个工作树里给三个 Codex TUI 各自分配独立的本机 Unix socket。同题同时等待，第二客户端分别提交 JPG、PNG，原 TUI 分别显示正确结果。后续指令只出现在目标 TUI | 只适用按此方式启动并有可靠绑定的 Codex。使用真实 Codex 与本机脚本模拟模型，未使用个人账号。未接管已经运行的普通终端 |

### 推荐的产品边界

1. 对能配置工具的客户端，可选用 [MCP 工具协议](https://modelcontextprotocol.io/specification/2025-11-25/server/tools)。让 Agent 主动调用拟议的 `ask_user`，显式提供问题、选项、题型。MCP 客户端的接入说明见 [Codex](https://developers.openai.com/codex/mcp/)、[Claude Code](https://code.claude.com/docs/en/mcp) 和 [OpenCode](https://opencode.ai/docs/mcp-servers/)。本次使用独立测试配置，其中 Codex 显式放行终端身份环境变量。未验证 Orca 全局配置是否会自动分发给各客户端。
2. 工具进程按自己的连接、终端身份和每次调用 ID 区分问题。会话身份不能从模型传参取得。桌面桥需另行校验本地连接、工作树、活动窗格、进程实例和唯一会话。环境变量只用于定位，不作为授权证明。只把不透明的问题标识和展示内容交给气泡，选项用稳定 ID。MCP 等待期间 Agent 可能仍显示 working，因此气泡要按真实待答请求进入队列，不能依赖 waiting 文本。超时、取消、断连、换会话和重复提交时撤掉旧按钮。原调用收到答案后再确认成功。
3. 内置选择题保留回原应用入口。可以另行评估用户主动打开的终端预览，只读取当前需要的画面，不记录终端正文。原生界面可能包含敏感信息。禁止将模型文本解释为按键。后续 M8.7 在独立确认后按菜单逐步核对并提交。
4. 需要原生答题或快速跟进的 Codex 可以单独适配 [App Server](https://developers.openai.com/codex/app-server/)。按终端创建回执绑定工作树、窗格、终端进程实例和独立服务。实验只在该服务内查找唯一等待线程，再通过 thread/resume 取得 item/tool/requestUserInput。遇到多个候选直接放弃。不同服务的请求 ID 可相同，不能全局复用。serverRequest/resolved 也可能代表请求被清理，测试另行核对脚本模型收到的工具输出、轮次完成和原终端显示。跟进用 turn/start，只在目标线程空闲时测试。生产化前还要解决并发启动、原终端先答、服务退出和多平台认证。

### 复跑新增实验

以下命令必须从仓库根目录执行。每次运行新建临时 Orca 配置并清理。不要对已有用户终端复用测试命令。

```sh
python3 experiments/orca_actions/mcp_clients.py
python3 experiments/orca_actions/terminal_preview.py
uv run --script experiments/orca_actions/codex_peer.py
```

- MCP 实验需要本机能执行 codex、claude、opencode。脚本在临时配置里注册测试工具，只记录身份是否匹配和握手阶段。没有调用模型。
- 终端实验只对脚本创建的两个菜单发送预设按键，不接受外部终端标识。
- 多终端实验需要 Codex CLI、项目 Godot 和 websockets 15.0.1。也可以在装有该依赖的 Python 环境直接执行。使用独立 CODEX_HOME 和回环地址上的模拟 Responses 服务。读取的屏幕内容只用于验证结果，不用于推断问题或决定按键。

参见[桌面快捷处理路线](../../docs/desktop-actions.md)。

## M8.4 原生终端题目与气泡联调

在 macOS、Orca 1.4.319、Godot 4.5.1 上使用真实 CLI 和独立测试仓库。三个模型提供方均由回环地址上的脚本模拟，无需个人账号或模型调用。测试中让各客户端调用自己的内置问题工具。用原版气泡展示中文问题与完整选项说明，用户选择并再次确认后，只向该实验创建的终端发预设输入。成功条件包括本地服务收到工具结果、原终端显示相符回复、没有重复调用。

![中文长选项在实验气泡中的显示](bubble.png)

| 客户端 | 单选与确认 | 多选 | 自填 | 同会话跟进 | 文件写入审批 |
| --- | --- | --- | --- | --- | --- |
| Codex CLI 0.177.4 | 下移、复读光标、确认。直接启动 CLI，实验开启 default_mode_request_user_input | 受控 App Server 可回传两个值，原生终端无多选标志 | 选择其他，Tab 补充备注。回传选项和 user_note 两项 | 通过 | 未实测 |
| Claude Code 2.1.201 | 下移、复读光标、确认 | 两次勾选后到复核页提交 | 选择自填后输入 | 通过 | 识别为非单选，未批准 |
| OpenCode 1.16.2 | 颜色光标在纯文本中不可见。数字可直接提交，在气泡确认后才发数字，绝不追加回车 | 数字勾选，Tab 复核后确认 | 选择自填后输入并确认 | 通过 | 识别为非单选，未批准 |

单选和多选均使用 Godot 气泡回放。补充说明和跟进使用固定测试输入。Codex 的备注编辑框可能通过 draft 单独返回，不能混进正文。OpenCode 在部分试跑中出现打勾后回复延迟，重复按键可能进入下一轮。脚本关闭可选插件和更新，使用本地测试服务，等待结果超时直接失败。不要自动补发。

从仓库根目录运行，需要三个 CLI、Python 3.9+、Git、Orca 和项目的 `.tools/Godot.app`。

```sh
python3 experiments/orca_actions/test_native_menu.py
python3 experiments/orca_actions/terminal_lab.py
python3 experiments/orca_actions/terminal_lab.py --interactive
python3 experiments/orca_actions/extra_cases.py
uv run --script experiments/orca_actions/codex_peer.py
```

默认回放使用 Godot 鼠标事件点第二项并确认，再跟进一句。`--interactive` 会依次弹出每个客户端的选择和确认气泡，每次最多等待 45 秒，手动模式不追加跟进。取消确认时不会提交，先前移过的光标不回退。`extra_cases.py` 覆盖自填、多选、审批排除，以及同一工作树两个 Codex 同时提问时原终端先回答、旧点击和重复点击被拒绝、另一题不受干扰。

### M8.5 座位映射和多选

在 macOS 的独立 Orca 中保留自带的状态钩子。最初逐个终端清空环境，导致 Claude Code 没有接到 Orca 的钩子，OpenCode 也找不到临时 HOME 下的 `.config/opencode/plugins/orca-opencode-status.js`。现在只向隔离服务传测试模型配置，沿用 Orca 初始化的终端环境。启动客户端前检查模型地址和配置路径。Claude Code 在 Orca 终端中以默认权限运行。单独观察到 Orca 的启动确认也能触发 waiting，仅凭该状态不能展示选择题。

`terminal_lab.py` 同时创建三个真实 CLI。每次把隔离服务的 worktree ps 和 terminal list 交给 `mapped_seats.cjs`，调用正式客户端的 combine 和 seat。脚本独立核对工作树、窗格、进程实例、终端句柄、Agent 类型、关联状态和三个稳定的小人 ID。三者开始均为 wait，依次答完后只有对应成员回到 idle。无需按标题配对或扫描全部终端内容。缺失钩子时，正式版仍可能缺少该成员。未测试用户自定义配置。

![多选气泡预览，使用虚构的中文题目](bubble-multi.png)

- 多选在气泡中使用复选框，至少勾选一项才能提交。切换座位、问题标识、题目或选项时清空。只有明确声明支持多选的实验请求才打开该模式。
- Claude Code 和 OpenCode 回放勾选两个格式，核对原生复核页，再确认测试服务收到两个答案。目前只覆盖这组固定手势。
- Codex 0.177.4 通过本机 `codex app-server generate-ts` 导出的 ToolRequestUserInputQuestion 没有多选属性，ToolRequestUserInputAnswer 的 answers 却是字符串数组。实测把多选标志加进原生问题，CLI 仍显示单选。不能靠答案数组、题干中的关键词或模型输出推断允许多选。
- `codex_peer.py` 使用专门声明为多选的第三个测试会话。气泡点选 PNG 和 JPG 后按请求 ID 一次回传两个字符串，脚本服务核对原始数组，原 TUI 显示收到两项。没有向普通单选题追加选项，也没有模拟两次回车。已有普通 Codex 终端仍不开放多选。

### 正式接入限制

- 只适配已经验证的英文菜单结构。题目和说明可含中文，气泡支持换行。终端自身把一项折成多行、菜单缺失或有草稿时，单选实验按不支持处理。没有验证其他版本。单选实验还逐字核对预先定义的题目与选项。不能把任意终端输出当作可信操作请求。
- 每次发送前复查工作树、窗格、句柄、进程实例、连接、当前画面和草稿。每个画面只尝试一次。读屏和发送是两次独立操作，期间仍可能换题，同文重现也无法区分。权限弹窗与一般问答必须分开。没有可靠请求身份和原子提交能力前，正式版只保留跳转。
- 实验脚本不接收外部终端 ID 和任意命令。Godot 测试入口只返回当前题的选项下标或下标列表。Orca 的终端输入用于本测试自己创建的临时面板，不能拿来当作与其他 Agent 通信的接口。当前未验证 Windows、远程环境、正常用户配置或真实模型的问题分布。

## M8.6 本地 MCP 接入（历史实验，已归档）

在仓库根目录运行 `python3 experiments/orca_actions/mcp_replay.py`。需要本地 Node、三个 CLI、Orca 和项目 Godot。此实验启动真实客户端和仓库中的 ask.cjs。模型响应来自本地脚本，Orca 快照来自隔离实例，交给归档回放适配器。测试驱动在 Godot 气泡中点击两个选项和提交，将下标交给桌面桥，核对工具结果、各自的终端回复和重复提交拒绝。正式版的设置、单选切换、多选和提交队列另由项目回放验证。

macOS 上使用 Orca 1.4.319、Codex CLI 0.177.4、Claude Code 2.1.201 和 OpenCode 1.16.2 通过。Claude Code 测试等待工具加载后再发固定测试题。测试配置只预先允许这一个本地问答工具，日常用户可能先看到授权提示。首次试跑发现 OpenCode 的 MCP 子进程可继承与测试桥不同的 HOME，脚本已显式对齐到同一临时目录。没有验证 Windows、远程客户端或签名安装包。

当前桌面入口继续使用 Orca 终端通道。

## ThinkRail 和 T3 Code 隔离回放

[ThinkRail](thinkrail_replay.cjs) 使用 0.5.0 桌面包内置服务与临时数据目录，覆盖单选、多选、过期点击和跟进。实测普通跟进使用 `session.prompt`，`nudge` 仅接受内部控制消息。

[T3 Code](t3_replay.py) 使用 0.1.17 CLI、本地服务和隔离的 Codex，核对完成回复、跟进、新轮次和旧点击。项目筛选用于 `thread list`，`thread show` 和 `thread send` 使用线程 ID。两套回放均使用本机模拟模型，命令见[隔离验收](../../docs/orca-questions.md#隔离验收)。
