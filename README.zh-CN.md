# AI 一小 · AI 1st Pri.

[English](README.md) · 简体中文

**哪个编程助手在等你？看谁举手了。**

AI 一小把桌面右边缘变成一间小教室。每个项目坐一排，每个 AI 编程助手是一位学生。它们忙着写代码时，你可以专心做自己的事。有人举手，鼠标移过去就能看见问题，点一下就回到对应会话。

## 选择版本 · v0.3.0 Alpha

| 版本 | 平台 | 下载 | 启动方式 |
| --- | --- | --- | --- |
| [3D · Godot](apps/desktop/) | Windows x64 | [3D ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.3.0/AI-1st-Pri-3D-v0.3.0-Windows-x64.zip) | `AI-1st-Pri.exe` |
| [Legacy · 2D](apps/legacy/) | Windows x64 | [Legacy ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.3.0/AI-1st-Pri-Legacy-v0.3.0-Windows-x64.zip) | `ai_1st_school_overlay.exe` |
| [Legacy · 2D](apps/legacy/) | macOS · Apple Silicon & Intel | [Legacy DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.3.0/AI-1st-Pri-Legacy-v0.3.0-macOS-universal.dmg) | AI 一小 Legacy |

[发布说明与 SHA-256 校验](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.3.0) · [往期版本](https://github.com/sanitor/ai_1st_pri/releases) · [发布流程](docs/releasing-macos.md)

**3D 版**需要支持 Vulkan 的显卡和可用的 Orca CLI。完整解压后双击启动，保留 `runtime` 文件夹。无需单独安装 Godot 或 Node.js。右键小人可编辑造型，按 Ctrl + 右键退出。离线试用可运行 `AI-1st-Pri.exe --demo`。[源码运行](apps/desktop/README.md#从源码运行)

![3D 教室与学生造型](apps/desktop/portrait-class.png)

<details>
<summary>历史下载</summary>

**[下载 Windows x64 · v0.2.0 ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/windows-v0.2.0/AI-1st-Pri-v0.2.0-Windows-x64.zip)** · **[下载 macOS · v0.1.0 DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.1.0/AI-1st-Pri-v0.1.0-macOS-universal.dmg)**

</details>

## Legacy 2D

以下说明适用于 Legacy 版。[快速上手](#快速上手)

![Paper Kite 项目向左展开四位学生，一位举手，一位举着星星。Orchard 和 Pebble 仍保持收起。](docs/screenshots/classroom-zh.png)

*Paper Kite 这一排里，举手的学生等你拿主意，举星星的学生有新成果等你看。截图使用真实应用界面、虚构会话和插画背景。*

## 快速上手

Legacy 版在两个平台均支持 **Orca**，另可试用 **ThinkRail** 和 **T3 Code**。

- Windows x64 请完整解压并运行 `ai_1st_school_overlay.exe`，保留 DLL 和 `data` 文件夹。需要 Microsoft Visual C++ x64 运行库。
- macOS 请打开通用 DMG，将「AI 一小 Legacy」拖入「应用程序」。

两个 Windows 包均未签名。macOS 仅使用 ad hoc 签名，未经 Apple 开发者身份认证或公证，系统可能提示风险或阻止启动。

1. **先让助手开始工作。** 启动 Orca，启用 CLI，打开一个编程助手会话。其他工具请查看[接入方法](#连接编排器)。
2. **打开 AI 一小。** 主屏右侧会出现学生。把鼠标移到学生身上，就能看到它在忙什么。
3. **回到对应会话。** 点击学生即可跳转。一个项目有多位学生时，先点桌牌展开这一排，再点想找的学生。

## 看懂小教室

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

> **共享屏幕前**，关闭「悬停显示任务摘要」可以隐藏任务与回复摘录。桌牌上的项目名、悬停时的工作区名和成员状态仍可能被看到。如果这些信息也需要保密，请点击「×」退出应用。

## 连接编排器

在「设置 → 会话来源」中单选，点击立即生效。切换时应用会停止旧连接，清空上一组学生。首次启动默认使用 Orca，以后只连接上次选择的来源。

| 编排器 | 实测版本 | 如何接入和跳转 |
| --- | --- | --- |
| Orca | 1.4.232 | 启动 Orca 并启用 CLI。点击学生定位对应终端。 |
| [ThinkRail](https://github.com/JetBrains/thinkrail)（实验） | 0.5.0 | 启动本机浏览器服务，使用默认地址 `localhost:24242`。点击学生打开对应聊天。 |
| [T3 Code](https://github.com/pingdotgg/t3code)（实验） | 0.1.16 | 确保应用能找到 `t3` 命令，在设置中选择一个或多个项目目录。本机环境匹配时打开本地线程，否则沿用官方链接。使用本地页面前请先配对浏览器。 |

主版本不同会报错并阻止连接，次版本不同会警告但可继续使用，仅补丁版本不同不提示。如果没有学生出现，请检查所选服务是否启动、项目中是否有活跃会话，以及是否开启了「仅显示需关注」。[查看接入说明和实机验证记录](docs/orchestrators.md)。

## 参与试用

欢迎在 [GitHub Issues](https://github.com/sanitor/ai_1st_pri/issues) 分享使用场景、建议或问题。反馈显示异常时，请写明系统版本、应用版本、会话来源、屏幕缩放比例和复现步骤。附图前请遮住项目名、路径和对话内容。

## 从源码运行

Windows 需要 Visual Studio 的「使用 C++ 的桌面开发」工作负载和 Flutter 3.44.8。在仓库根目录执行以下命令。

```powershell
cd apps/legacy
flutter pub get --enforce-lockfile
flutter run -d windows
```

在 Mac 上安装 Xcode 和支持 macOS 桌面的 Flutter，CI 使用 Flutter 3.44.3。启动所选编排器后，在仓库根目录运行以下命令。

```sh
cd apps/legacy
flutter pub get --enforce-lockfile
flutter run -d macos
```

开发时在同一目录运行 `dart analyze --fatal-infos` 和 `flutter test`。在 macOS 上运行 `flutter test tool/readme_test.dart` 可重新生成中英文截图。[截图工具](apps/legacy/tool/readme_test.dart)只渲染使用虚构数据的 Flutter 界面，不采集桌面。

[Flutter 工程](apps/legacy/) · [角色设计](docs/appearance.md) · [技术方案](docs/technical-design.md) · [Godot 3D 实验](experiments/godot_m7/README.md) · [Desktop CI/CD](.github/workflows/desktop.yml) · [跨平台发布清单](docs/releasing-macos.md) · [Apache 2.0 许可证](LICENSE)
