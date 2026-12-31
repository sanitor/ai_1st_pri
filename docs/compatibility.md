# Which actions can I use? · 来源兼容性

[中文](#中文) · [Technical test log / 逐项实测记录](source-acceptance.md)

## English

Choose one source in **Settings → Source**. These are the versions we tested, not minimum requirements. An action appears only when the client exposes enough information to identify its target. Disable Privacy mode and enable excerpts and bubble actions to reply.

| Source | Read and navigate | Answer or follow up |
| --- | --- | --- |
| Orca 1.4.319 · Codex CLI | Status, result, terminal | Recognized menus, including supported asynchronous choices. Custom answer or follow-up when available |
| Orca · Claude Code | Status, result, terminal | Recognized choices, custom answers and follow-ups. One-time decisions for certain new text files |
| Orca · OpenCode | Status, result, terminal | Recognized choices, custom answers and follow-ups. Handle permission prompts in the client |
| ThinkRail 0.5.0 | Desktop app. Selecting a chat may need Accessibility access | One structured question with single or multiple choices. Follow up after successful completion |
| T3 Code 0.1.17 | Add a project folder first. Open the original thread to answer a pending question | Follow up on a verified finished run |
| Local Codex index | Local threads only. May show writing while awaiting input. Without a registered desktop handler, Open session copies a resume command | Read-only |

The desktop runs on Apple Silicon, Windows x64 and Ubuntu x64. The interactive checks above ran on macOS using isolated sessions. Windows and Linux still need separate end-to-end action tests. If no matching action appears, open the original session. Check the original client before repeating a submission with an uncertain result.

## 中文

在「设置 → 来源」选择一个应用。表中列出实测版本，最低兼容版本尚未确定。客户端能确认目标时才会显示操作。想在气泡里答题，需要关闭隐私模式并开启摘录与气泡操作。

| 来源 | 查看和定位 | 气泡里能处理的事 |
| --- | --- | --- |
| Orca 1.4.319 · Codex CLI | 状态、回复、对应终端 | 已识别的菜单和部分异步选择题，按题型自填，完成后追加 |
| Orca · Claude Code | 状态、回复、对应终端 | 支持的选项、自填和追加。部分新建文本文件可单次允许或拒绝 |
| Orca · OpenCode | 状态、回复、对应终端 | 支持的选项、自填和追加。授权回原应用处理 |
| ThinkRail 0.5.0 | 桌面会话，定位聊天可能需要辅助功能权限 | 单个结构化问题的单选、多选，成功完成后追加 |
| T3 Code 0.1.17 | 先添加项目目录。等待答题时回原线程处理 | 已确认结束的轮次可以追加 |
| 本地 Codex 索引 | 只显示本机会话。等待时可能仍显示写字。未注册桌面协议时跳转会复制恢复命令 | 只读 |

桌面支持 Apple Silicon、Windows x64 和 Ubuntu x64。以上交互在 macOS 隔离会话中验证，Windows 和 Linux 仍需分别验收。气泡里没有对应操作时请打开原会话。提交后若未确认结果，先回原应用核对，避免重复执行。
