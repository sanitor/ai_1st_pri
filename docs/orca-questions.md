# 在气泡里答题、跟进和查看产物

打开设置 → 应用设置 → **悬停任务摘录**，即可阅读最近回复。需要发送内容时，再打开 **气泡操作 · 实验版**。操作开关按来源分别保存在本机，默认关闭。关闭摘录会暂停所有气泡操作。

## 读懂气泡

展开项目后，气泡跟随当前指向的成员。开启摘录时，成员名优先使用会话标题。Orca 缺少标题时依次尝试自定义名称、任务标题、提问开头和匹配到的终端标签名。长标题会省略。关闭摘录后不再用对话内容命名。

正文单独滚动。支持回复的会话会将输入框固定在底部，滚到末尾后换行也会保留最后一行。Orca 中的 Codex 即使正在回看较早的内容，也可以在完成后跟进。悬停不会替你翻页。

正文标注「AI 回复」「你」或「任务摘要」。可交互的问题和文件授权分别显示「AI 提问」和「请求确认」。仅有标题时无法确定发言人，按摘要展示。气泡保留最近一次回复，不包含完整对话历史。

普通 Markdown 表格保留行列。超过四列时按行拆成带字段名的列表。图片提供点击入口，不自动加载。项目内图片用系统查看器打开，Markdown 中的 HTTPS 图片链接显示域名，点击后交给浏览器。外部站点可以看到浏览器请求，请先确认域名。未识别的内容请点「打开会话」查看。

![虚构的封面导出结果与图片入口](screenshots/classroom/orca-summary-table.png)

## 试用

1. 把指针停在举手的小人上。支持的题目会显示完整选项。圆圈表示单选，方框表示多选。右上角箭头切换等待成员。
2. 点选后按「提交」。单选支持自填时，直接在下方输入会清空选项，重新点选会清空输入。Codex 将自填内容作为「以上都不是」的备注。
3. 完成后，点击「打开文件」调用系统默认查看器。要继续这一轮工作，在下方输入一句话再点「发送」。例如「请把封面换成浅绿色」。这会实际发起新任务，可能消耗模型额度。「我看过了」只改变本机提醒。
4. 点气泡底部的「打开会话」可以回到原应用。此按钮无需开启摘录或实验功能。提交过程中请勿同时操作原终端。显示未确认时，先回原会话核对。

Orca 里的 Codex 可以边工作边提问。如果终端还显示题目和选项，气泡直接列出选项。如果只能看到待答提示，先点「查看选项」。这会展开原终端的待答菜单，气泡刷新后可以点选，仍需点击「提交」才会回答。异步问题只支持一题单选，自填和多题请打开原会话。

![虚构的完成回复、项目图片和跟进输入框](screenshots/classroom/orca-summary-follow.png)

悬停和滚动不抢键盘焦点。点击输入框开始输入，按 Esc 关闭。切换成员、请求变更或气泡关闭时清空草稿。有效输入会点亮发送按钮。输入框内按 Enter 发送，Alt + Enter（Mac 上的 Option + Return）换行。纯选项和权限确认仍需点击提交。Orca 中 Claude Code 与 OpenCode 的选择题自填框只支持单行，完成后追加任务支持多行。全文最多 96 个字符，支持中文、字母、数字及常用标点。每个非空行以字母、汉字或数字开头。红字表示格式不支持。请勿输入密码、令牌或其他敏感信息。

## 各来源能力

| 来源 | 答题 | 追加一句 | 验证情况 |
| --- | --- | --- | --- |
| Orca · Codex CLI | 普通单选题和自填备注、异步单选题 | 已完成且识别到空输入框 | macOS 隔离终端通过 |
| Orca · Claude Code | 一道单选或多选题、单选自填 | 同上 | macOS 隔离终端通过 |
| Orca · OpenCode | 一道单选或多选题、单选自填 | 同上 | macOS 隔离终端通过 |
| ThinkRail | 单个结构化问题、普通选择和短文本对话框 | 成功完成且无排队任务 | 0.5.0 桌面服务通过单选、多选、追加和过期点击回放 |
| T3 Code | 等待时回原线程处理 | 已完成、没有待答请求且能核对最新回复 | 0.1.17 CLI 通过追加、新轮次和过期点击回放 |
| 本地 Codex 索引 | 只读 | 不支持 | 不修改本地数据库 |

Windows 已接入同一套界面和适配器，尚缺 Windows 实机验证。Orca 只支持本地可写终端。三个客户端共用 Orca CLI，不需要安装 tmux、注册 MCP 或修改 Agent 配置。终端只匹配已验证的英文菜单结构，题目和选项可含中文。说明列对齐时可合并续行，Codex 支持中文题目换行和汉字、ASCII 选项名对应的跨行说明。未识别的布局、多题问卷、已有草稿、手动勾选、无法核对等待事件时保留跳转。

## 文件和单次授权

**打开产物**只需要摘录开关。气泡最多列出三个由最近回复明确指出的文件或图片链接。项目内文件支持 PNG、JPEG、WebP、GIF、BMP、PDF、MP4、MOV、WebM、WAV、MP3、TXT 和 Markdown。识别 Markdown 链接、行内代码和独立路径，不遍历目录。本地文件只接受可核对的普通文件。拒绝路径越界、符号链接、多重硬链接、隐藏路径和可执行文件。点击时重新读取回复并核对文件标识和修改信息。系统默认查看器由用户的文件关联决定。只打开可信的文件。

**单次授权**只开放 Orca 中 Claude Code 的一种创建请求。当前必须是本地工作树根目录下尚不存在的简单命名 TXT 或 Markdown 文件，显示完整路径和最多 8 行的内容，且终端停在单次允许的位置。已知指令文件、命令、覆盖、删除、外发、发布以及长期授权均留在原应用。没有默认选择。选中「仅允许这一次」或「拒绝」后还要按提交。允许后检查实际文件内容，拒绝后检查客户端拒绝记录和目标文件仍不存在。不要对不可信的终端开启此功能。

![虚构的单次新建文件请求](screenshots/classroom/orca-summary-permission.png)

## 读写边界

- 只为悬停目标读取额外的终端画面或线程内容。桥接进程本机解析，气泡不接收完整终端。应用不保存输入和回复正文。Orca CLI 通过命令参数传入短文本，本机进程工具可能在执行时看到它。提交后的内容由来源应用按其自身规则处理。
- Codex 异步单选要求 Orca 返回明确的 `request_user_input_async`、题目和等待状态，同时终端显示单题队列或展开的菜单。悬停时不发送按键。点击「查看选项」或提交折叠队列中的选择时，使用 Shift + 左方向键展开菜单。核对题目、每一项和光标后才能提交。计时器变化不会清除选择。
- 每个按键前复核终端实例、Agent、等待事件和预期画面。自填文字或跟进先核对原生输入位置。单行输入先发送文字，再核对回显，最后发送回车。多行通过 Orca 的整段粘贴和提交操作一次发送，无法在两者之间单独核对回显。若画面仍停在同一帧，最多额外读两次，不重发按键。中途停止时已移动的光标、勾选或输入可能仍留在原窗口。
- 终端读屏与输入不是原子操作。仍有换题、用户同时输入、终端退出和画面伪造的风险。「已发送」表示观察到相应状态变化或接口回执，不代表任务完成。T3 的发送命令也可能把消息解释为对刚出现问题的回答。仅在自己控制的可信会话里试用。

## 隔离验收

从仓库根目录运行。需要 macOS、本地 Orca CLI、三个客户端、Node、Python 3 和项目的 Godot。测试建立独立的临时工作树和本机脚本化模型，不向日常终端发按键。

```sh
python3 experiments/orca_actions/native_replay.py --wrapped
python3 experiments/orca_actions/native_replay.py --multi --wrapped
python3 experiments/orca_actions/interaction_replay.py
python3 experiments/orca_actions/interaction_replay.py --history
python3 experiments/orca_actions/interaction_replay.py --queued
python3 experiments/orca_actions/interaction_replay.py --race
python3 experiments/orca_actions/interaction_replay.py --permission allow
python3 experiments/orca_actions/interaction_replay.py --permission reject
node experiments/orca_actions/thinkrail_replay.cjs /Applications/ThinkRail.app
node experiments/orca_actions/thinkrail_replay.cjs /Applications/ThinkRail.app --multi
python3 experiments/orca_actions/t3_replay.py --cli /绝对路径/t3
python3 apps/desktop/verify_classroom.py
```

`--queued` 使用真实 Codex CLI 和 Orca 终端。隔离账号没有日常托管账号的等待通知，测试回放这部分元数据，验证悬停只读、第二项选择、模型收到的回复和重复提交保护。

前两条可加 `--interactive` 手动点选。单次文件授权只在测试项目内对固定的虚构文本执行。另两个来源的回放分别需要 ThinkRail 0.5.0 桌面包和 T3 Code 0.1.17 CLI 配合本机 Codex。按实际安装位置替换路径。

### Windows 实机待验收

- 在仓库根目录运行 `python apps/desktop/verify_classroom.py`，再用打包版打开实验开关。
- 在临时项目中检查窄终端换行、中文输入与回显，核对同一工作树中的两个 Agent 互不串答。先从原应用回答，再点旧气泡，确认新题没有收到输入。
- 用含空格和中文的项目路径打开 PNG、PDF，确认走系统文件关联。替换或移除文件后，旧入口应失效。
- 在不同 DPI 的显示器间切换主屏，检查气泡定位、滚动、输入焦点释放和透明区域穿透。
