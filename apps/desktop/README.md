# AI First Pri · AI 一小 · Windows、macOS 与 Ubuntu Linux

发布包内置 Godot 4.5.1 运行时、Node.js 24 和 15,000 / 5,000 两档模型。Mac 版打开 DMG 后拖入「应用程序」，需要 macOS 14 以上的 Apple Silicon 设备。Windows 版完整解压后运行 `AI First Pri.exe`。默认使用 Direct3D 12，可手动切换到 Vulkan。默认连接 Orca，也可在设置中切换至 T3 Code、ThinkRail 或本地 Codex。详见[来源设置和插件接口](../../docs/orchestrators.md)。使用 `& ".\AI First Pri.exe" --demo` 可离线试用。详见[使用说明](WINDOWS.txt)和[打包与发布](../../docs/releasing.md)。

源码版可以先开 AI 一小，稍后再启动 Orca。每次连接失败后等待 5 秒重试。Windows 先查找进程 PATH，再查找当前用户和系统的常规安装目录。若显示「未找到 Orca CLI」，检查安装目录下的 `resources\bin\orca.exe`。自定义安装可以将该目录加入用户 PATH 后重新启动 AI 一小。仅在 Orca 内置终端运行 `orca` 成功，无法证明从资源管理器启动的程序也能找到它。

## 目录导航

[软件架构与数据流](../../docs/architecture.md) · [M7 造型、减面和性能实验归档](../../experiments/godot_m7/desktop/README.md)

| 目录或入口 | 用途 |
| --- | --- |
| `run.py`、`study.gd` | 源码启动、模型准备和 Godot 场景入口 |
| `classroom/`、`sources/` | 教室状态、项目分组、偏好和编排器适配 |
| `render/`、`overlay/` | 模型、材质、动画、桌面交互和弹窗 |
| `macos/`、`windows/`、`linux/` | 启动器、GNOME 扩展和系统集成 |
| [tools/](tools/) | 建模、预览导出和性能测试命令 |
| `tests/`、`verify_classroom.py` | 离线测试、模拟来源和录屏场景 |
| `generated/` | 本地生成的模型和预览，可重新生成，不入库 |

## macOS

打包需要完整的 Xcode 26 或更高版本。构建脚本将共享 SVG 背景还原为无圆角的方形图层，按 [Apple 图标设计指引](https://developer.apple.com/design/human-interface-guidelines/app-icons/) 交给 `actool` 编译，生成 `Assets.car` 和兼容旧系统的 `.icns`。Windows 保留原始 SVG 的圆角和尺寸。

已在 Apple Silicon 上验证 Metal 渲染。源码运行需要 Godot 4.5.1 Standard、Node.js 24、Python 3.11 和 Xcode 命令行工具。将 Godot.app 放在 /Applications 或仓库的 .tools 目录，也可把 GODOT 指向包内可执行文件。在仓库根目录执行以下命令。

```sh
cd apps/desktop
python3.11 -m venv .venv
.venv/bin/python -m pip install --only-binary=:all: -r requirements.txt
npm ci --ignore-scripts
.venv/bin/python run.py --orca --blue --projects
```

保留上面的工作目录。离线回归使用虚构项目，覆盖主屏贴边、透明像素穿透、缩放、分页、造型、保存和模拟连接。打包脚本下载并核对 Godot 导出模板和 Node.js，生成当前 CPU 架构的本地签名应用。应用包可独立运行，无需 Python、Godot 编辑器、系统 Node 或开发目录。

```sh
.venv/bin/python verify_classroom.py
.venv/bin/python ../../scripts/package-3d-macos.py
open "../../dist/AI First Pri.app"
```

也可以在 Finder 双击应用。退出后用 `open "../../dist/AI First Pri.app" --args --demo` 打开离线教室。用 `"../../dist/AI First Pri.app/Contents/MacOS/AI First Pri" --orca-check` 测试真实 Orca 刷新，完成后自动退出，不切换终端。设置保存在 `~/Library/Application Support/Godot/app_userdata/AI 1st Pri Clay Study/orca-appearance.cfg`。本地和 CI 构建均使用 ad hoc 签名，未公证。GitHub 发布 Apple Silicon DMG。Intel Mac 尚未验证。

## Ubuntu / Linux

已在 Ubuntu 24.04（X11 / GNOME 46）和 Ubuntu 26.04（Wayland / GNOME 50）上验证 Vulkan 渲染。源码运行需要 Godot 4.5.1 Standard（放在 PATH 或仓库 `.tools/Godot_v4.5.1-stable_linux.x86_64`，或设置 `GODOT`）、Node.js 24+ 和 Python 3.11（可用 `uv venv --python 3.11 .venv` 创建）。在仓库根目录执行：

```sh
cd apps/desktop
uv venv --python 3.11 .venv
uv pip install --python .venv/bin/python --only-binary=:all: -r requirements.txt
npm ci --ignore-scripts
.venv/bin/python run.py --orca --blue --projects
```

- 离线演示：`.venv/bin/python run.py --classroom-demo --blue`
- 离线回归（有桌面或通过 `xvfb-run`）：`.venv/bin/python verify_classroom.py`
- 便携打包（生成 `dist/AI-First-Pri-v<版本>-Linux-x64.tar.gz`，内置 Godot 与 Node.js，无需在目标机器安装依赖）：
  ```sh
  .venv/bin/python ../../scripts/package-3d-linux.py
  ```
- GNOME Wayland 增强（Ubuntu 26.04 / GNOME 46–50）：运行 `apps/desktop/linux/install-gnome-extension.sh` 安装轻量桌面桥接扩展，提供右边缘贴边、置顶、全工作区固定和外部窗口唤起。X11 会话（如 Ubuntu 24.04 GNOME X11）无需扩展即可直接使用 EWMH 与 `xdotool`。
- 设置保存在 `~/.local/share/godot/app_userdata/AI 1st Pri Clay Study/orca-appearance.cfg`。

## 从源码运行

在仓库根目录用 PowerShell 执行。安装 Python 3.11 x64、Node.js 24 和 Godot 4.5.1 Standard，将 `GODOT` 指向控制台版可执行文件，或将两个 Godot EXE 解压到仓库根目录的 `.tools`。

```powershell
cd apps/desktop
py -3.11 -m venv .venv
.\.venv\Scripts\python.exe -m pip install --only-binary=:all: -r requirements.txt
npm ci --ignore-scripts
.\.venv\Scripts\python.exe run.py --orca --blue --projects
```

首次启动会生成模型。运行 `godot --headless --quit-after 12 -s tests/desktop_unit.gd` 可单独检查桌牌几何、靠边布局、点击分流、退出、造型返回和项目服装存储。Windows 3D 打包会自动运行这些检查，CI 另跑 Orca 桥接测试。完整离线回归在有图形桌面的 Windows 上运行 `.\.venv\Scripts\python.exe verify_classroom.py`。以下保留各阶段的预览、实验和性能记录。

### 先试交互

在已经准备好 Godot 和模型的 Windows 工作区双击 [classroom-demo.cmd](classroom-demo.cmd)，或运行 `python run.py --classroom-demo --blue`。演示提供 9 个虚构项目、14 个成员，默认开启模拟摘录。悬停冒问号的小人，点选一种封面处理方案，该成员会继续写字。真实会话仍在原应用里回答。点第一排小人展开，再点任一成员选中并收起。演示中按住 Alt 或 Option 点成员可循环切换写字、等待、完成、空闲、中断和掉线。右键点人物打开造型编辑。齿轮打开设置，旁边的 × 和 Ctrl + 右键都能退出程序。演示不读取真实会话，不定位终端，也不读写真实外观或设置。

## README

在 Windows 上按上面的步骤准备好模型和 Godot 控制台版，将 libwebp 的 `img2webp` 加入 PATH 或用 `IMG2WEBP` 指定完整路径。运行 `python -m tools.preview.record_readme` 重新生成仓库首页的三段英文动图。脚本使用演示数据、实际 3D 场景和设置窗口，桌面背景与鼠标由[录制脚本](tests/readme.gd)绘制。它不截取系统桌面，不访问真实会话，也不读写个人偏好。中间帧在 `.godot/readme/`，最终 WebP 位于 [docs/screenshots](../../docs/screenshots)。

### M7.15 造型编辑

在 `--projects` 和演示中，右键点击要编辑的同学。也可以在「设置 → 外观 → 成员」里切换项目、选择成员，在右侧直接编辑。按部位选择的操作参考了[任天堂介绍的 Mii 创建流程](https://www.nintendo.com/en-gb/Support/Troubleshooting/How-to-Create-a-Mii-on-Nintendo-Switch-1497985.html)，界面和人物使用本项目的造型。保留圆脸、无鼻设计和六种状态动作。

| 页面 | 可选项目 |
| --- | --- |
| [发型](../../docs/screenshots/classroom/portrait-0.png) | [18 种发型](../../docs/screenshots/classroom/portrait-hair.png)分为经典、中长发、造型三页，共用 10 种发色。左右拖动头像可以看到背面 |
| [眼睛](../../docs/screenshots/classroom/portrait-1.png) | 原版立体眼睛和 6 种眼型，6 种瞳色，大小、间距各 5 档。查看[正面眼型对照](../../docs/screenshots/classroom/portrait-eyes.png) |
| [表情](../../docs/screenshots/classroom/portrait-2.png) | 5 种眉形、5 种嘴型、4 种脸颊效果、7 种肤色 |
| [配饰](../../docs/screenshots/classroom/portrait-3.png) | 眼镜、[发饰](../../docs/screenshots/classroom/portrait-flower.png)、[头戴耳机](../../docs/screenshots/classroom/portrait-phones.png)、[口罩](../../docs/screenshots/classroom/portrait-mask.png)可以叠戴，每组各有 5 款。镜框 6 色，其余各 8 色，换款和摘下都保留配色 |

左侧可拖动完整头像旋转，右侧卡片单独展示正在挑选的部件。旧配置中已移除的最深肤色改用相邻色，旧倾角不再生效。随机造型、恢复默认、撤销和重做都只更新草稿，支持 Ctrl + Z、Ctrl + Y。切换成员或设置页会保留每位成员的草稿。点「放弃修改」恢复这位成员上次保存的造型。按 Esc 或点 × 关闭设置，关闭窗口或切换来源会丢弃未保存的草稿。点「保存造型」只更新这位同学，真实项目下次启动仍保留，演示只保留到退出。[同一项目的五位同学](../../docs/screenshots/classroom/portrait-class.png)共用制服，眉眼、发型、肤色、眼镜分别设置。首次接入时，程序为新项目随机分配制服，为新成员单独随机生成形象，并在本机保存。已有的手动选择和旧版预设都会保留。新成员默认不戴发饰、耳机和口罩。旧配置中的彩色小花和耳机会保留原款和配色。

[经典发型与耳机的多角度对照](../../docs/screenshots/classroom/portrait-fit.png)展示前、斜、侧、背视图。[头模与短发对照](../../docs/screenshots/classroom/portrait-skull.png)可检查额角、后脑和耳下的弧线。侧分保留原始模型，短发使用贴合头型的网格。其他款式使用连续曲面塑造发际线、发流和后脑轮廓，再按需添加发髻、马尾或辫子。发饰根据发面深度定位，耳机按发型调整头梁和耳罩。运行 `python3 run.py --blue --demo-check --review-dir <目录>` 会额外生成 `styles-0.png` 到 `styles-6.png`，依次展示三页发型、配饰和三页叠戴对照。

自定义眉眼和嘴型绘制在头部曲面，预览使用固定光照，桌面动作中使用实时遮蔽。镜框在环境光遮蔽之后绘制，保留深度测试，不向遮蔽深度图写入镜框。

### M7.13 设置和关注筛选

| 设置页 | 内容 |
| --- | --- |
| [来源](../../docs/screenshots/classroom/settings-source.png) | 选择来源、检查安装、管理 T3 Code 目录 |
| [应用设置](../../docs/screenshots/classroom/settings-app.png) | 关注筛选、悬停任务摘录、缩放和项目翻页 |
| 外观 | [项目服装](../../docs/screenshots/classroom/settings-project.png)即时生效，[成员造型](../../docs/screenshots/classroom/settings-agent.png)直接在右栏编辑，点「保存造型」生效 |

正式桌面窗口的左栏依次为「应用设置」「来源」「外观」「关于」。[多教室模式](../../docs/multiple-classrooms.md)支持每台 Orca 主机独立停靠和最小化。演示窗口保留「来源」页。展开「外观」可选「项目」和「成员」。程序会记住当前设置页、外观子页和展开状态。

[教室设置](../../docs/screenshots/classroom/orca-settings.png)仅在项目模式和离线演示显示。首次启动按系统语言显示中文或英文。点击「应用设置 → 语言」中的「English」或「中文」立即切换，项目模式会记住选择，演示模式只在本次运行中生效。齿轮和退出按钮在班级门牌右侧，项目翻页控件位于门牌下方。教室设置和学生造型共用一个窗口，在当前显示器居中弹出，不跟随队列的大小和位置移动。按住顶部标题区域可拖动窗口，重新打开时恢复居中。点击大小百分比恢复默认，滚轮和加减按钮使用相同缩放。项目装不下一列时才出现页码，点页码可翻页，橙色表示其他页有待关注项目。

开启「仅显示需关注」后，保留存在等待输入、未读完成或中断成员的整个项目。展开仍能看到该项目的其他成员。清空后只显示「查看全部」入口，新的待办会自动出现。真实项目模式在本机保存筛选和缩放。

### M8.9～M8.15 气泡操作

[使用说明](../../docs/orca-questions.md)。受支持来源的气泡操作默认开启，按来源保存选择。Orca 走统一终端通道，支持答题、追加和限定的文件授权。ThinkRail 支持单题回答和追加消息，T3 Code 支持完成后追加消息。开启任务摘录后可通过系统默认查看器打开项目内产物。

### M8.1 本机待办

将鼠标从学生移入[气泡](../../docs/screenshots/classroom/attention.png)。仅在项目视图的待办中提供相应操作。

- 「我看过了」只针对本次未读完成。小人熄灯托腮，本机待关注人数同步减少，原应用的已读状态保持不变。
- 等待气泡的右上角显示「‹ 当前序号/等待人数 ›」。点左右箭头查看上一位或下一位，首尾不可用的箭头置灰。目标项目的主桌换成这位成员，气泡同步更新。必要时自动翻页，不展开项目。切换本身不会消灯或激活外部应用。

来源能标识本次结果时，标记可在重启后恢复。其他情况下只在连续观察到同一状态和摘录时生效。详见[桌面快捷处理](../../docs/desktop-actions.md)。

### M7.14 悬停任务摘录

首次安装默认开启「悬停任务摘录」，设置会记住选择。开启后，悬停优先显示当前成员的「最近回复」，没有可用回复时显示「任务」。气泡随正文增高，最多占屏幕可用高度的 70%。长回复会适度加宽。鼠标移入正文气泡后，滚轮只滚动摘录，标题保留在顶部。拖选正文后按 ⌘C 或 Ctrl+C 复制选区，移开自动收起。仅有状态时气泡依然穿透。气泡、标题和正文字号按系统显示缩放，单行标题加粗。桌牌保持固定高度和字号，桌面太窄时只收窄牌面，优先保留项目名、收起操作或页码。不读取终端正文和工具参数，不保存回复或任务内容。关闭后立即清除，旧请求返回也不会重新显示。摘录可能包含私密内容，共享屏幕前请关闭。气泡中的项目名和 Agent 名称仍可见。

## M7.12 贴右单列与可选项目视图

运行 `python run.py --orca --blue`。默认单列靠右。沿用 2D 教室的前后排遮挡，前排头顶盖住后排腿脚。2D 排距约为座位高度的 5/6，3D 画布上下有额外留白，排距取画布高度的 72% 并四舍五入到整像素。工作区扣除任务栏后，首排占一个完整座位，其余每排只增加一个排距。角色大小由当前缩放决定。单列放得下全部角色时不分页，中键不翻页。只有放不下时才分页，增加会话不会自动加宽窗口。窗口缩放、DPI 或工作区变化后重算容量。

本机工作区高 1528 px，150% 缩放。[默认 270 px 单列](../../docs/screenshots/classroom/orca-replay.png)排距 194 px，可放 7 人。缩至 135 px 后排距 97 px，可放 15 人。[11 人单列模拟回放](../../docs/screenshots/classroom/orca-fit.png)已核对翻页、缩小后自动合并和恢复原尺寸。

### 可选的项目视图

用 `python run.py --orca --blue --projects` 启动。默认每个项目占一行，按 repoId 区分同名项目。旧数据缺少 repoId 时回退到原始 repo，再回退到工作区。收起时优先展示需要关注、工作中、其他已连接和未连接的成员。展开期间保留代表，直到收起或代表离开。

- 悬停角色时，[整排左侧的奶油色气泡](../../docs/screenshots/classroom/hover-preview.png)左侧依次显示状态图标、项目名、成员图标和 Agent 名称。右侧显示项目待关注人数/总人数，开启摘录后的等待气泡改为待答导航。Orca 优先使用显式设置的 Agent 名称，未命名时使用类型。下方直接显示[可选正文](../../docs/screenshots/classroom/orca-summary.png)。中文优先用加粗幼圆，英文和数字优先用 Arial Rounded MT Bold，缺少时回退到系统字体。统计包含折叠和其他页的成员，来源断线时显示重试提示。气泡使用独立透明窗口，向右指向当前排，仅在拖选正文后请求键盘焦点。移开后隐藏，不改变主窗口宽度。左侧可用宽度不足 100 像素时隐藏气泡。
- 点小人向左展开同项目成员，再点任一成员收起，选中的小人留在主列。要回到对应的 AI 应用，点气泡底部的「打开会话」。关闭摘录时也能打开会话。仅主动展开的项目占用额外宽度。[成员向左滑出](../../docs/screenshots/classroom/orca-slide.png)沿用 2D 的 220 毫秒缓出动画。[收起](../../docs/screenshots/classroom/orca-close.png)用 180 毫秒，等成员滑回主列后再缩窄窗口。展开时可点桌牌从当前位置收回。状态气泡和翻页牌跟随桌椅移动，成员到位后才接受点击。展开、成员翻页和收起时，镜头中线固定在最右列，只向左扩展视野。[同一姿势的主列对比](../../docs/screenshots/classroom/orca-axis.png)左为展开前，右为展开后。
- 项目行高度溢出时中键翻页。展开后中键切换同组的其余成员，每次最多 4 人，窄屏按工作区宽度减少同时出现的成员，保持主列靠右。Ctrl + 中键翻项目页。只有展开后成员超过一页时，代表左边的桌牌才显示页码。左键点击页码循环翻页。橙色感叹号表示其他页有成员需要关注，离线时取消提醒。
- 在「外观 → 项目」里可拖动左侧全身预览旋转试穿。右侧有 6 款上衣、5 款裤子、4 款鞋，分别有 7、6、6 种配色，项目内立即同步。运动套装固定同色系运动裤，水手套装固定藏青格纹裤。[套装模式](../../docs/screenshots/classroom/settings-locked.png)下裤型和裤色不可编辑，鞋子可单独搭配。切回普通上衣恢复上次独立选择的裤子。Ctrl + 左键切换领型并保留配色，Shift + 左键切换个人基础预设。已保存的自定义外观优先。`user://orca-appearance.cfg` 保存来源、目录和外观等[本地偏好](../../docs/architecture.md#状态保存与隐私)。项目内新成员继承服装，模拟测试不修改真实偏好。

[展开效果](../../docs/screenshots/classroom/orca-projects.png)使用模拟会话。实机回放检查同名项目隔离、代表优先级、定位目标、服装共享、个人外观和配置重新加载。

## M7.11 其他布局与个人外观

[双列 14 人实机回放](../../docs/screenshots/classroom/orca-grid.png) · [紧凑单列回放](../../docs/screenshots/classroom/orca-replay.png) · [Windows 偶发长帧记录](../../docs/technical-design.md#m7-已知问题--windows-实时窗口偶发长帧)

默认单列。仅在手动切换或显式传入 `--grid` 后允许双列。保留 `--compact` 参数兼容之前的启动命令。以下操作用于未开启项目视图的常规模式。

| 操作 | 效果 |
| --- | --- |
| Ctrl + 中键 | 在单列和双列间切换，保持鼠标所指的会话在当前页 |
| 中键 | 循环翻页 |
| Shift + 左键 | 切换该角色的整套外观，不跳转终端 |
| 左键 | 定位唯一关联的终端 |

常规模式下外观按当前会话标识保留，跟随排序、布局和翻页。角色离开快照或关闭预览后清除。这里只使用已有的蓝衣和绿衣两套造型，未接入 Flutter 的持久化衣柜。标签和动作气泡各自按座位定位。回放按工作区容量生成模拟会话，覆盖首屏所有点击目标、两套独立造型、换列、翻页和末页未连接会话。

## M7.10 Orca 实时角色

Windows 本地实验。准备下文的 Godot、Python 和减面依赖，确保 Node 在 PATH 中并启用 Orca CLI。在本目录运行下列命令。

```powershell
.\.venv\Scripts\python.exe run.py --orca --blue
```

左键点角色定位终端，悬停显示状态图标、项目名、待关注人数/总人数和 Agent 名称，滚轮调整大小，常规模式右键退出。项目模式右键编辑造型，Ctrl + 右键退出。布局与翻页见上表。保留原座位的相对顺序，每个角色独立维护动作进度。工作中写字，等待确认时抬头冒问号，未读完成举笔亮灯，已读完成或空闲时托腮，中断时出现乱线气泡。终端未连接或整个来源掉线时，[同学趴桌侧睡](../../docs/screenshots/states/sleep-desktop.webp)，鼻泡随呼吸起伏，跳转暂停。恢复连接后按最新状态继续。普通 `--overlay` 仍只播放本地动作。

[实时控制器](classroom/classroom_live.gd)通过[后台轮询](classroom/session_feed.gd)调用[插件宿主](sources/host.cjs)，由 [Orca 插件](sources/orca/index.cjs)复用[快照与定位](sources/orca/client.cjs)，不启动 HTTP 服务。完成后间隔 2.5 秒刷新，读取失败时保留角色、显示离线、禁止跳转并在 5 秒后重试。不保存会话正文，不向 Godot 传递终端句柄。只有在项目视图手动打开摘录时才传递简短文本。仅左键触发定位，执行前重新解析原座位。新旧回执均检查导航结果和返回的标识，失败后最多重新解析并再试一次。

### 验证

`python verify_classroom.py` 在临时目录执行完整离线检查，包括桥接、单列、双列、项目回放、演示、模拟终端联调和动画及 LOD 检查。不会调用真实 Orca。演示可用 `python run.py --blue --demo-check --review-dir generated/previews` 重建造型页与五人对照图。下面列出单项命令，最后一项会只读真实快照。项目回放可加 `--review-dir 目录` 输出悬停、镜头、展开、收起、设置和摘录的对照图。

```powershell
node --test tests/orca_bridge.test.cjs ../../experiments/orca_live/test.cjs
.\.venv\Scripts\python.exe run.py --orca-integration --blue
.\.venv\Scripts\python.exe run.py --orca-replay generated/orca-replay.png --blue --compact
.\.venv\Scripts\python.exe run.py --orca-replay generated/orca-grid.png --blue --grid
.\.venv\Scripts\python.exe run.py --orca-replay generated/orca-projects.png --blue --projects
.\.venv\Scripts\python.exe run.py --orca-check --blue
```

[多状态回放图](../../docs/screenshots/classroom/orca-replay.png)来自模拟数据。回放检查顺序变化、翻页、离线、无连接、空列表和点击目标，不调用 Orca。[隔离联调](tests/orca_integration.gd)通过 Godot 窗口输入信号发起点击，使用后台线程、Node 子进程和实际的座位解析及回执校验函数。[模拟终端](tests/orca_fixture.cjs)替代所有 Orca 命令，不移动系统指针。点击时校验最近绘制的座位身份、尺寸和该像素的透明度。刷新中点击会保留原会话，重复点击不覆盖目标。原会话已失效时取消跳转。测试覆盖透明角落、无连接、排序变化、旧句柄重试、回执不符、同人数换人、离线和重连。真实跨应用点击和前台窗口恢复仍需实测。

`--orca-check` 只读真实快照，不切换终端。可加 `--orca-frames 1800` 延长到约一分钟。从首份快照到达时开始，记录首帧、P99、最慢帧及超过 50 ms 的帧数。LIVE 日志中 poll 属于 tick，draw 表示 frame_pre_draw 至 frame_post_draw，tail 包含窗口处理及后续等待。监测时间单位为毫秒。

单屏 150% 缩放、3 个 Agent、2 个可定位。Intel 核显 Vulkan 的 900 帧实测为 30.00 FPS，最慢 51 ms。重复启动仍观察到 476–492 ms 的偶发长帧，其中一次 488 ms 帧里轮询不足 1 ms，绘制段 487 ms。CDB 采样捕获 Intel Vulkan 驱动等待 GPU 同步。此前 20 人固定场景达标不能代表实时窗口消除了长帧，触发等待的具体原因未定。

Windows 启动器和源码预览都可通过 `--driver d3d12` 或 `--driver vulkan` 指定后端。本机 Godot 4.5.1 的 D3D12 异步读回触发 0x80070057 并退出，启动器禁用该组合，D3D12 改用同步指针采样。1800 帧真实轮询测得 29.79 FPS，P99 为 34 ms，仍有一次 491 ms 长帧。

在 AMD Radeon 860M（驱动 32.0.22024.3004，150% 缩放）上，v0.6.2 的 Vulkan 窗口透明区域呈纯黑，D3D12 下能正确透出桌面。用 `--demo` 启动后，在学生背后切换两个不同颜色的背景，确认左侧留白跟随变色且桌牌仍可见。无头测试和单独读取渲染纹理无法验证桌面合成。
