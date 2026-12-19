<p align="center">
  <img src="apps/desktop/classroom.svg" width="104" height="104" alt="AI 1st Pri.">
</p>
<h1 align="center">AI 一小 · AI 1st Pri.</h1>
<p align="center">
  <a href="apps/desktop/"><img alt="Godot 4.5.1" src="https://img.shields.io/badge/Godot-4.5.1-478CBF?logo=godotengine&amp;logoColor=white"></a>
  <a href="apps/desktop/orca_bridge.cjs"><img alt="Node.js 24" src="https://img.shields.io/badge/Node.js-24-43853D?logo=nodedotjs&amp;logoColor=white"></a>
  <a href="apps/legacy/"><img alt="Flutter Legacy" src="https://img.shields.io/badge/Flutter-Legacy-1769AA?logo=flutter&amp;logoColor=white"></a>
  <a href="https://github.com/sanitor/ai_1st_pri/actions/workflows/desktop.yml"><img alt="Desktop CI" src="https://github.com/sanitor/ai_1st_pri/actions/workflows/desktop.yml/badge.svg?branch=main"></a>
  <a href="LICENSE"><img alt="Apache 2.0" src="https://img.shields.io/badge/License-Apache_2.0-147D72"></a>
</p>
<p align="center">
  <a href="README.md">English</a> · 简体中文 &nbsp; | &nbsp;
  <a href="#下载">下载</a> · <a href="#给每位同学捏张脸">捏脸</a> · <a href="#legacy-2d">Legacy 2D</a> · <a href="#开发与测试">开发</a>
</p>

<p align="center"><strong>不离开编辑器，也能一眼看出哪个编程 Agent 在等你。</strong></p>

![编辑器旁有五位小学生。Atlas 停笔托腮，悬停就看见它在问距离单位。点击 Kite 桌牌，三位同学收起后再展开。](docs/screenshots/hero.webp)

**Atlas 在等你选英里还是公里，Kite 的测试已经跑完了。** 你可以继续写代码，抬眼看一下桌面右侧的小教室。一个小人代表一个 Agent，一个项目坐一排。想接着聊，点一下小人就能回到对应的 Orca 标签页。

*动图录自英文版 3D 界面，使用虚构会话和绘制的桌面背景。*

## 下载

**v0.4.0 Alpha**

| 版本 | 平台 | 下载 | 启动方式 |
| --- | --- | --- | --- |
| [3D · Godot](apps/desktop/) | Windows x64 | [3D ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.4.0/AI-1st-Pri-3D-v0.4.0-Windows-x64.zip) | `AI-1st-Pri.exe` |
| [Legacy · 2D](apps/legacy/) | Windows x64 | [Legacy ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.4.0/AI-1st-Pri-Legacy-v0.4.0-Windows-x64.zip) | `ai_1st_school_overlay.exe` |
| [Legacy · 2D](apps/legacy/) | macOS · Apple Silicon & Intel | [Legacy DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.4.0/AI-1st-Pri-Legacy-v0.4.0-macOS-universal.dmg) | AI 一小 Legacy |

[发布说明与 SHA-256 校验](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.4.0) · [往期版本](https://github.com/sanitor/ai_1st_pri/releases) · [发布流程](docs/releasing-macos.md)

<details>
<summary>历史下载</summary>

[3D & Legacy · v0.3.0](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.3.0)

**[下载 Windows x64 · v0.2.0 ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/windows-v0.2.0/AI-1st-Pri-v0.2.0-Windows-x64.zip)** · **[下载 macOS · v0.1.0 DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.1.0/AI-1st-Pri-v0.1.0-macOS-universal.dmg)**

</details>

### 先用 30 秒逛逛教室

完整解压 **3D Windows ZIP**，保留 `runtime` 文件夹。在解压目录打开 PowerShell，运行

```powershell
.\AI-1st-Pri.exe --demo
```

点桌牌展开一排，点小人轮流看五种动作，右键试试捏脸。演示使用虚构项目，无需 Orca，也不会读写你的真实偏好。

**连接真实会话**时，先启动 Orca 并启用 CLI，确保能从命令行运行 `orca`。打开一个 Agent 会话，再双击 `AI-1st-Pri.exe`。3D 版需要支持 Vulkan 的显卡，已内置 Godot 和 Node.js。点小人直达会话，点桌牌查看同项目的其他成员。按 Ctrl + 右键可退出。

> 两个 Windows 包均未签名。macOS 版使用 ad hoc 签名，未经 Apple 开发者身份认证或公证。建议先核对发布页提供的 SHA-256。

## 给每位同学捏张脸

**让你常用的 Agent 一眼就能认出来。** 右键点小人，或者在设置里选好项目和成员，打开「学生造型」。换个发型，调一调眼睛和表情，再左右拖动，看看眼镜和耳机从侧面看是否合适。

![英文捏脸界面实录，依次选择发型、发色、瞳色、表情、眼镜、小花和耳机，再旋转查看效果。](docs/screenshots/editor.webp)

从 **6 种发型、10 种发色、5 款镜框**开始，还能细调眼睛的大小、间距和角度。眼镜、小花和耳机可以叠戴。想换个思路就点「随机造型」，随时可以撤销或重做。保存只影响这位同学。

### 同一个项目，穿同一套校服

![英文教室设置实录，调整上衣、裤子和鞋子时，Kite 的三位学生同步换装。](docs/screenshots/uniform.webp)

看中间一排，**Kite 的三位同学一起换了校服**，上下两排的 Atlas 和 Bloom 仍穿原来的颜色。新项目首次出现时会随机分配校服，新成员自动继承项目服装，单独生成长相。选择保存在本机，重启后也认得出谁是谁。

## 一眼看懂五种状态

| 工作中 | 等你确认 | 完成未读 | 空闲 | 中断或失败 |
| :---: | :---: | :---: | :---: | :---: |
| ![低头写字](apps/desktop/desktop.webp) | ![停笔托腮](apps/desktop/waiting-desktop.webp) | ![举笔亮灯](apps/desktop/done-desktop.webp) | ![左右张望](apps/desktop/idle-desktop.webp) | ![冒出乱线气泡](apps/desktop/error-desktop.webp) |

- **悬停看问题。** 气泡显示状态、Agent、工作区和待关注人数。打开「悬停任务摘录」，有内容时还能看到简短的问题或回复。
- **点击回会话。** 点小人可唤起 Orca 并定位对应标签页。点木质桌牌向左展开同项目成员，再点一次收起。
- **给桌面留空间。** 默认只占屏幕右侧一列，透明区域的点击会落到下方应用。滚轮调整大小，桌面高度放不下时才翻页。
- **只看需要你的项目。** 打开「仅显示需关注」，保留等待确认、完成未读或中断的项目。其他页有待办时，页码会高亮。
- **随时切换中英文。** 3D 版首次启动时跟随系统，中文系统显示中文，其余默认英文。点击设置标题旁的「English」或「中文」即可切换。齿轮旁的 × 用于退出程序。

> **准备共享屏幕？** 3D 版默认关闭任务摘录。即使关了摘录，项目名、工作区和状态仍可能可见。如果这些信息也需要保密，请先退出小教室。

## Legacy 2D

![英文版 2D 教室中，一个项目向左展开，有人举手等待输入，有人举着星星提示结果未读。](docs/screenshots/classroom.png)

喜欢 2D 画风、使用 macOS，或希望接入其他会话来源，可以选择 Legacy 版。两端均支持 **Orca**，另可试用 **ThinkRail** 和 **T3 Code**。这里举手代表等待输入，举起星星代表完成未读。

<details>
<summary>查看 Legacy 安装、会话来源和外观设置</summary>

Windows 版请保留可执行文件旁的 DLL 和 `data` 文件夹，需要 Microsoft Visual C++ x64 运行库。macOS 版打开 DMG，将「AI 一小 Legacy」拖入「应用程序」。

从「设置 → 会话来源」选择一个编排器。点桌牌展开项目，再点成员回到会话。右键小人可编辑个人外观和项目服装。

<img src="docs/screenshots/settings.png" width="34%" alt="Legacy 设置与会话来源"> <img src="docs/screenshots/appearance.png" width="53%" alt="Legacy 学生造型和姿势预览">

| 编排器 | 实测版本 | 如何接入和跳转 |
| --- | --- | --- |
| Orca | 1.4.232 | 启动 Orca 并启用 CLI。点击学生定位对应终端。 |
| [ThinkRail](https://github.com/JetBrains/thinkrail)（实验） | 0.5.0 | 启动本机浏览器服务，使用默认地址 `localhost:24242`。点击学生打开对应聊天。 |
| [T3 Code](https://github.com/pingdotgg/t3code)（实验） | 0.1.16 | 确保应用能找到 `t3` 命令，在设置中选择一个或多个项目目录。本机环境匹配时打开本地线程，否则沿用官方链接。使用本地页面前请先配对浏览器。 |

主版本不同会报错并阻止连接，次版本不同会警告但可继续使用，仅补丁版本不同不提示。如果没有学生出现，请检查所选服务是否启动、项目中是否有活跃会话，以及是否开启了「仅显示需关注」。[查看接入说明和实机验证记录](docs/orchestrators.md)。

</details>

## 开发与测试

| 工程 | 从源码运行 | 回归检查 |
| --- | --- | --- |
| [3D · Windows](apps/desktop/README.md#从源码运行) | 准备 Godot 4.5.1、Python 3.11、Node.js 和 Vulkan 环境 | 在 `apps/desktop` 激活项目环境后运行 `python verify_classroom.py` |
| [Legacy · Windows 与 macOS](apps/legacy/) | 配置 Flutter 和 Visual Studio C++ 或 Xcode。在 `apps/legacy` 执行 `flutter pub get --enforce-lockfile`，再执行 `flutter run -d windows` 或 `flutter run -d macos` | `dart analyze --fatal-infos` 和 `flutter test` |

[重新录制演示](apps/desktop/README.md#readme) · [角色设计](docs/appearance.md) · [技术方案](docs/technical-design.md) · [持续集成](.github/workflows/desktop.yml) · [发布流程](docs/releasing-macos.md) · [Apache 2.0 许可证](LICENSE)

欢迎在 [GitHub Issues](https://github.com/sanitor/ai_1st_pri/issues) 提交建议或问题。请注明版本、系统、显示缩放比例和会话来源。附图前请遮住私人项目名、路径和聊天内容。
