<p align="center">
  <img src="apps/desktop/classroom.svg" width="104" height="104" alt="AI First Pri">
</p>
<h1 align="center">AI 一小 · AI First Pri</h1>
<p align="center">
  <a href="apps/desktop/"><img alt="Godot 4.5.1" src="https://img.shields.io/badge/Godot-4.5.1-478CBF?logo=godotengine&amp;logoColor=white"></a>
  <a href="apps/desktop/sources/host.cjs"><img alt="Node.js 24" src="https://img.shields.io/badge/Node.js-24-43853D?logo=nodedotjs&amp;logoColor=white"></a>
  <img alt="v0.8.1 Beta" src="https://img.shields.io/badge/v0.8.1-Beta-E88B38">
  <img alt="macOS Apple Silicon" src="https://img.shields.io/badge/macOS-Apple_Silicon-333333">
  <img alt="Windows x64" src="https://img.shields.io/badge/Windows-x64-0078D4">
  <img alt="Ubuntu Linux x64" src="https://img.shields.io/badge/Ubuntu-x64-E95420">
  <a href="https://github.com/sanitor/ai_1st_pri/actions/workflows/desktop.yml"><img alt="Desktop CI" src="https://github.com/sanitor/ai_1st_pri/actions/workflows/desktop.yml/badge.svg?branch=main"></a>
  <a href="LICENSE"><img alt="Apache 2.0" src="https://img.shields.io/badge/License-Apache_2.0-147D72"></a>
</p>
<p align="center">
  <a href="README.md">English</a> · 简体中文 &nbsp; | &nbsp;
  <a href="https://sanitor.github.io/ai_1st_pri/zh.html">互动演示</a> · <a href="#下载">下载</a> · <a href="#给每位同学捏张脸">捏脸</a> · <a href="#支持的系统和应用">兼容性</a> · <a href="#开发与测试">开发</a>
</p>

<h2 align="center">省下来的时间，归你。</h2>

**AI 一小把编程 Agent 变成屏幕右边的一列 3D 小同学。** 他们在不同项目里忙着，你不用挨个切回去看。谁在等你拿主意，谁刚交了结果，余光一扫就知道。

![《省下来的时间，归你。》片段。五位同学从任务列表移到屏幕右侧。逛商城时 Kite 举笔亮灯，她查看测试结果，确认后继续挑包。](docs/screenshots/slow.webp)

屏幕只用留出一列课桌。剩下的地方，你可以研究下一个技术方向，和朋友约周末，或者再想想，那个包到底买芥末黄还是湖蓝。同学举手问封面要导出什么格式？选好 PNG，点「提交」，接着挑。

*短片使用应用里的 3D 小人和气泡。入座动画是影片转场，工作区、购物页和会话均为虚构演示。片中展示的是回原应用确认的流程。*

## 下载

**AI First Pri v0.8.1 Beta** · [更新说明](docs/releases/v0.8.1.md) · [所有版本](https://github.com/sanitor/ai_1st_pri/releases)

**升级提示**　点小人展开项目，再点任一成员收起并留下他。要回 AI 应用，点气泡里的「打开会话」。请先退出旧版。

| 平台 | 下载 | 校验 |
| --- | --- | --- |
| macOS 14+ · Apple Silicon · Metal | [Mac DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-macOS-arm64.dmg) | [SHA-256](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-macOS-arm64.dmg.sha256) |
| Windows x64 · Vulkan | [Portable ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Windows-x64-Portable.zip) | [SHA-256](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Windows-x64-Portable.zip.sha256) |
| Ubuntu 24.04 / 26.04 x64 · Vulkan | [AppImage](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Linux-x64.AppImage) | [SHA-256](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Linux-x64.AppImage.sha256) |

首次升级到 0.8 系列请手动安装。上表三种包支持在「应用设置」中检查更新、切换 Beta / Stable 频道和后台下载。更新包验证通过后，点击「重启更新」安装。Windows 和 Linux 的原地升级仍在验证。[更新机制与网络说明](docs/desktop-updates.md)

发行包均内置 Godot 和 Node.js。安装前请核对 SHA-256。

- **Mac** 打开 DMG，把 AI First Pri 拖到「应用程序」。此版本采用 ad hoc 签名，未经 Apple 公证，首次打开可能被系统拦截。
- **Windows** 完整解压 Portable ZIP，保留 `current` 文件夹和 `Update.exe`，双击顶层 `AI First Pri.exe`。Windows 包未签名。
- **Ubuntu / Linux** 授予 AppImage 执行权限后打开。支持 X11 与 Wayland。GNOME 扩展和手动安装脚本见下方 TAR.GZ。

手动更新版 · [Windows ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Windows-x64.zip) · [Linux TAR.GZ](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Linux-x64.tar.gz)

**先试试虚构教室**。退出已运行的教室后，在 Mac 终端运行 `open -a "AI First Pri" --args --demo`，在 Windows 解压目录的 PowerShell 运行 `& ".\AI First Pri.exe" --demo`，或在 Ubuntu TAR.GZ 解压目录运行 `./"AI First Pri" --demo`。演示不读取真实会话或个人设置。

## 一列课桌，或者只留一位同学

<img align="right" width="136" alt="最小化的教室，Orca 木牌下方只留一位同学" src="docs/screenshots/classroom/minimized.png">

**开发版预览** · 以下功能在主线中，尚未包含在 v0.8.1 下载包中。

把木牌拖到任意显示器的左边或右边，松手前可以预览停靠位置。需要更多空间时，点木牌上的减号，只留下最需要你关注的那位同学。点小人就能回到对应项目。

准备共享屏幕？在[应用设置](docs/screenshots/classroom/settings-app.png)打开「隐私模式」，桌牌和成员名换成编号，气泡只显示状态和人数。切换会清空未发送的草稿。关闭后恢复之前的摘录和操作偏好。

[看开发计划](ROADMAP.md) · [各来源验收记录](docs/source-acceptance.md)

<br clear="right">

## 这一问，在气泡里就能答

![封面已完成，气泡里可打开文件、标记已读、回到原会话或追加任务](docs/screenshots/classroom/orca-summary-follow.png)

1. **看结果。** 悬停在小人上阅读最近回复，点文件名用系统查看器打开项目里的图片、PDF 等产物。
2. **答一句。** 在支持的会话里选答案或自填，确认后提交。任务完成后还能追加一句，比如「再导出一份透明背景的」。
3. **接着忙自己的。** 点「我看过了」熄灯，或者用箭头切到下一位等你回答的同学。

| 来源 | 气泡答题 | 完成后追加 |
| --- | --- | --- |
| Orca · Codex CLI、Claude Code、OpenCode | 支持，题型因客户端而异 | 支持 |
| ThinkRail | 单个问题，支持单选和多选 | 支持 |
| T3 Code | 回原线程 | 支持 |
| 本地 Codex 索引 | 只读 | 只读 |

「悬停任务摘录」和受支持来源的「气泡操作」默认开启，可在「设置 → 应用设置」中关闭。关闭摘录也会暂停气泡操作。提交会操作真实会话，可能消耗模型额度。仅在可信会话中使用，提交时不要同时操作原终端。Orca 中的 Claude Code 仅对部分新建文本文件提供单次授权。Windows 气泡操作仍待真机验证。[查看支持范围和限制](docs/orca-questions.md)

## 支持的系统和应用

[按客户端查看可用操作](docs/compatibility.md#中文)

![支持 macOS、Windows 和 Ubuntu。Orca 默认可用，T3 Code、ThinkRail 和 ChatGPT 中的 Codex 为实验接入，Microsoft Copilot 桌面版还在预研。](docs/screenshots/support-zh.svg)

实测 Apple Silicon Mac、Windows 11 x64 以及 Ubuntu 24.04（X11 / GNOME 46）与 Ubuntu 26.04（Wayland / GNOME 50）。Mac 上部分会话跳转和最小化恢复仍待验证。ThinkRail 没有辅助功能权限时可能需要手动选择聊天；Linux 下支持 Orca（自动识别 `/opt/Orca/orca-ide` 与 CLI shim，规避系统屏幕阅读器 `/usr/bin/orca`）、本地 Codex、T3 Code 与 ThinkRail。

设置会检查当前来源和依赖。悬停「显示位置」查看路径，点击可在文件管理器中定位。缺少应用时可打开官方下载页，安装后点「重新检测」。

在「设置 → 来源」同时打开多间教室。Orca 每台主机一间，ThinkRail、T3 Code 和本地 Codex 各一间。点「查找主机」刷新已配对的 Orca 主机，点来源旁的齿轮配置应用。每间教室可以独立停靠、最小化，重启时恢复。详见[多教室模式](docs/multiple-classrooms.md)。以下是实测版本，最低兼容版本尚未确定。

| AI 桌面应用 | 实测版本 | 连接与跳转 |
| --- | --- | --- |
| Orca | 1.4.314 / 1.4.319 | 启用 Orca CLI。点气泡里的「打开会话」切换到对应终端。先启动教室也会自动重连。 |
| T3 Code（实验） | 0.1.17 | 在设置里添加已在 T3 Code 打开的项目目录，点气泡里的「打开会话」打开桌面线程。 |
| ThinkRail（实验） | 0.5.0 | 启动桌面稳定版。教室通过客户端内置接口读取状态，重名或无法确认目标时提示手动选择。 |
| ChatGPT 中的 Codex（实验） | ChatGPT 26.1215.5372.0 | 读取本机 Codex 会话索引，点击打开对应线程。系统未注册桌面协议时复制恢复命令。 |

无需单独启动浏览器服务。Codex 只显示本地会话，部分运行中的任务可能正在等待确认。[连接设置和状态说明](docs/orchestrators.md)

**接下来想接什么？** [Microsoft Copilot 独立桌面版](docs/orchestrators.md#microsoft-copilot-桌面版预研)还在研究如何获取 Cowork 任务，和 GitHub Copilot 是两个产品。还没有发布日期。

通过 Orca 已可使用 Claude Code 和 OpenCode。我们也在收集独立接入它们以及 Cursor、Gemini CLI 的需求。[告诉我们你最想接入的应用。](https://github.com/sanitor/ai_1st_pri/issues/new)

## 一眼看懂六种状态

| 工作中 | 等你确认 | 完成未读 | 空闲 | 中断或失败 | 掉线 |
| :---: | :---: | :---: | :---: | :---: | :---: |
| ![低头写字](docs/screenshots/states/desktop.webp) | ![抬头冒问号](docs/screenshots/states/waiting-desktop.webp) | ![举笔亮灯](docs/screenshots/states/done-desktop.webp) | ![停笔托腮](docs/screenshots/states/idle-desktop.webp) | ![冒出乱线气泡](docs/screenshots/states/error-desktop.webp) | ![趴桌侧睡，鼻泡随呼吸起伏](docs/screenshots/states/sleep-desktop.webp) |

![编辑器旁有五位小学生。Atlas 抬头冒问号，悬停就看见它在问距离单位。点击 Kite 桌牌，三位同学收起后再展开。](docs/screenshots/hero.webp)

- **悬停看问题。** 气泡显示状态、项目名、Agent 和人数。移入气泡滚动阅读，拖选后按 ⌘C 或 Ctrl+C 复制。缩小小人时气泡和桌牌文字仍保持原有字号。
- **留在桌面处理提醒。** 开启摘录后，点「我看过了」让完成的小人熄灯。等待答复时，右上角改为「‹ 当前序号/等待人数 ›」。点箭头前后切换，主桌和气泡同步更新，项目保持折叠。这些操作只影响本机显示。
- **选择常看的成员。** 点小人向左展开同项目成员，再点任一成员收起，选中的小人留在主列。要回到对应的 AI 应用，点气泡底部的「打开会话」。
- **给桌面留空间。** 默认只占屏幕右侧一列，透明区域的点击会落到下方应用。滚轮调整大小，桌面高度放不下时才翻页。
- **只看需要你的项目。** 打开「仅显示需关注」，保留等待确认、完成未读或中断的项目。其他页有待办时，页码会高亮。
- **随时切换中英文。** 首次启动时跟随系统，中文系统显示中文，其余默认英文。点击设置左栏底部的「English」或「中文」即可切换。齿轮旁的 × 用于退出程序。

> **准备共享屏幕？** 共享前请关闭「悬停任务摘录」。即使关了摘录，项目名、工作区和状态仍可能可见。如果这些信息也需要保密，请先退出小教室。

## 给每位同学捏张脸

**让你常用的 Agent 一眼就能认出来。** 右键点小人，或者在「设置 → 外观 → 成员」里选好项目和成员，直接在右侧编辑。换个发型，调一调眼睛和表情，再左右拖动，看看眼镜和耳机从侧面看是否合适。

![英文捏脸界面实录，依次选择发型、发色、瞳色、表情、眼镜、小花和耳机，再旋转查看效果。](docs/screenshots/editor.webp)

从 **[18 种发型](docs/screenshots/classroom/portrait-hair.png)、10 种发色**里选一组，还能细调眼睛的大小和间距。眼镜、[发饰](docs/screenshots/classroom/portrait-flower.png)、[耳机](docs/screenshots/classroom/portrait-phones.png)和[口罩](docs/screenshots/classroom/portrait-mask.png)可以叠戴，每组各有 5 款，单独选色。换个款式，颜色会保留。想换个思路就点「随机造型」，随时可以撤销或重做。保存只影响这位同学。

### 同一个项目，穿同一套校服

![英文教室设置实录，调整上衣、裤子和鞋子时，Kite 的三位学生同步换装。](docs/screenshots/uniform.webp)

看中间一排，**Kite 的三位同学一起换了校服**，上下两排的 Atlas 和 Bloom 仍穿原来的颜色。在[「外观 → 项目」](docs/screenshots/classroom/settings-project.png)里，拖动小人就能转身试穿。上衣、裤子和鞋子可以分别选款和配色。选[运动或水手套装](docs/screenshots/classroom/settings-locked.png)后会自动配好裤子，鞋子仍可自由搭配。新项目首次出现时会随机分配校服，新成员自动继承项目服装，单独生成长相。选择保存在本机，重启后也认得出谁是谁。

## 开发与测试

使用 Godot 4.5.1、Python 3.11 和 Node.js 24。按 [macOS](apps/desktop/README.md#macos)、[Ubuntu / Linux](apps/desktop/README.md#ubuntu--linux) 或 [Windows](apps/desktop/README.md#从源码运行) 准备开发环境后，在 `apps/desktop` 运行 `python verify_classroom.py`。

[软件架构](docs/architecture.md) · [录制演示](apps/desktop/README.md#readme) · [插件接口](docs/orchestrators.md#插件接口) · [CI](.github/workflows/desktop.yml) · [打包与发布](docs/releasing.md) · [Apache 2.0](LICENSE)

[提交问题或建议](https://github.com/sanitor/ai_1st_pri/issues)时请注明应用版本、系统版本、显示缩放和会话来源。截图请隐去项目名、路径和对话内容。
