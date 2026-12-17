# AI 一小 · AI 1st Pri.

[English](README.md) · 简体中文 · [下载 macOS Alpha](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.1.0) · [从源码运行](#从源码运行)

**不用来回切换窗口，瞥一眼就知道哪个编程助手在等你。** AI 一小把主屏右边缘变成一间小教室。每个项目占一行，每位学生代表一个 Agent。看到有人举手，悬停读一眼问题，点击就能回到对应会话。

![Paper Kite 项目向左展开四位学生，其中一位举手询问是否保留封面插图。Orchard 和 Pebble 仍保持收起。](docs/screenshots/classroom-zh.png)

*截图取自当前 Flutter 界面，背景为演示插画。所有项目、工作区和消息均为虚构。*

## 选择版本

| | [v0.1.0 macOS Alpha](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.1.0) | 当前源码版 |
| --- | --- | --- |
| 会话来源 | Orca | Orca、ThinkRail、T3 Code 三选一 |
| 界面语言 | 简体中文 | 跟随系统、简体中文、英文 |
| 悬停摘要 | 有内容时始终显示 | 可以关闭 |
| 学生外观 | 项目统一服装、成员独立外观 | 增加服饰、配饰和首次随机形象 |

**安装 Alpha** 时，请先启动 Orca 并启用 CLI。下载适用于 Apple Silicon 和 Intel 的通用 DMG，打开后将应用拖入「应用程序」。发布页提供 SHA-256 校验文件。当前安装包使用 Apple Development 证书签名，尚未公证，macOS 可能会阻止启动。

[Windows x64 Alpha](https://github.com/sanitor/ai_1st_pri/releases/tag/windows-v0.2.0) 支持下列功能。完整解压 ZIP，运行 `ai_1st_school_overlay.exe`。此版本未签名，需要 Visual C++ x64 运行库。

## 看懂小教室

图里的 **Paper Kite** 项目有四位学生，来自不同工作区。其中两位需要关注。一位正举手等你确认印刷版的封面，另一位举着星星，表示有新完成的工作等你查看。

| 学生的动作 | 会话状态 |
| --- | --- |
| 低头写字 | 正在工作 |
| 举手 | 等待输入或确认 |
| 举起星星 | 已完成，结果未读 |
| 托腮 | 空闲、完成已读，或编排器未提供已读信息 |
| 趴桌 | 任务中断或失败 |
| 半透明 | 终端未连接，或编排器离线时保留的上次画面 |

- **展开项目**。点击多人项目的小人或桌牌，同一项目的其他成员会向左展开。点「收起」或再次点桌牌即可折叠。
- **回到会话**。展开后点击具体成员即可跳转。只有一位成员时，点击直接跳转。Orca 窗口最小化时，应用也会尝试将它唤起。
- **查看进度**。悬停显示工作区、Agent 类型、状态，以及来源提供的任务或回复摘录。Orca 的未读标记按工作区共享，同一工作区里已完成的成员会一起改变已读状态。
- **只看需要处理的项目**。打开「仅显示需关注」，保留等待输入、有未读结果或任务中断的项目。其他页有成员需要关注时，翻页按钮会高亮。

学生列贴着主屏右边缘纵向居中，透明区域的点击会落到下方应用。

## 调整设置和外观

<p>
  <img src="docs/screenshots/settings-zh.png" width="34%" alt="设置面板，包含缩放、关注筛选、任务摘要、会话来源和语言">
  <img src="docs/screenshots/appearance-zh.png" width="53%" alt="学生外观面板，左侧实时预览，右侧选择发型、发色和面容">
</p>

点击**齿轮**，可以在 **0.6× 到 1.6×** 之间缩放学生、切换语言或选择编排器。所有设置保存在本机，下次启动自动恢复。

**右键点击学生**可以直接编辑这位成员，也可以从「设置 → 学生外观」进入。上衣、裤子和鞋子由整个项目共享，发型、发色、眼睛、眉毛、嘴型、脸颊和眼镜按成员分别设置。可预览六种姿势，预览不会改变真实任务状态。统一服装和个人外观可以分别重置。

新项目和新成员首次出现时会随机分配形象，之后沿用已保存的选择。不同编排器的外观配置相互独立。[查看造型和动作图集](docs/appearance-preview.png)。

> **共享屏幕前**，关闭「悬停显示任务摘要」可以隐藏任务与回复摘录。桌牌上的项目名、悬停时的工作区名和成员状态仍可能被看到。如果这些信息也需要保密，请点击「×」退出应用。v0.1.0 Alpha 尚无摘要开关。

## 连接编排器

在「设置 → 会话来源」中单选，点击立即生效。切换时应用会停止旧连接，清空上一组学生。首次启动默认使用 Orca，以后只连接上次选择的来源。

| 编排器 | 实测版本 | 如何接入和跳转 |
| --- | --- | --- |
| Orca | 1.4.232 | 启动 Orca 并启用 CLI。点击学生定位对应终端。 |
| [ThinkRail](https://github.com/JetBrains/thinkrail)（实验） | 0.5.0 | 启动本机浏览器服务，使用默认地址 `localhost:24242`。点击学生打开对应聊天。 |
| [T3 Code](https://github.com/pingdotgg/t3code)（实验） | 0.1.16 | 确保应用能找到 `t3` 命令，在设置中选择一个或多个项目目录。本机环境匹配时打开本地线程，否则沿用官方链接。使用本地页面前请先配对浏览器。 |

主版本不同会报错并阻止连接，次版本不同会警告但可继续使用，仅补丁版本不同不提示。如果没有学生出现，请检查所选服务是否启动、项目中是否有活跃会话，以及是否开启了「仅显示需关注」。[查看接入说明和实机验证记录](docs/orchestrators.md)。

## 从源码运行

Windows 需要 Visual Studio 的「使用 C++ 的桌面开发」工作负载和 Flutter 3.44.8。在仓库根目录执行以下命令。

```powershell
cd experiments/flutter_overlay_spike
flutter pub get --enforce-lockfile
flutter run -d windows
```

在 Mac 上安装 Xcode 和支持 macOS 桌面的 Flutter，CI 使用 Flutter 3.44.3。启动所选编排器后，在仓库根目录运行以下命令。

```sh
cd experiments/flutter_overlay_spike
flutter pub get
flutter run -d macos
```

开发时在同一目录运行 `dart analyze --fatal-infos` 和 `flutter test`。在 macOS 上运行 `flutter test tool/readme_test.dart` 可重新生成中英文截图。[截图工具](experiments/flutter_overlay_spike/tool/readme_test.dart)只渲染使用虚构数据的 Flutter 界面，不采集桌面。

[Flutter 工程](experiments/flutter_overlay_spike/) · [角色设计](docs/appearance.md) · [技术方案](docs/technical-design.md) · [发布清单](docs/releasing-macos.md) · [Apache 2.0 许可证](LICENSE)
