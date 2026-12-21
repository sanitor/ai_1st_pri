# M7 · Godot 3D 纸娃娃技术路线

[3D 桌面应用](../../apps/desktop/)发布 Windows x64 版，[Legacy 2D](../../apps/legacy/)保留 Windows 和 macOS 版。以下为 M7 历史记录。**单人实时写字样例已完成透视机位校准。** 早期简化模型同机 10 人连续写字的 CPU 在 Compatibility 下为 24.18%，Metal 两次分别为 4.59% 和 7.61%，[复测数据与限制](bench/README.md#metal)支持继续预研。后续发布安排见[桌面发布说明](../../docs/releasing-macos.md)。

[造型比较页](art/index.html) · [概念原图](art/styles.png) · [M7.1 桌面窗口](window/README.md) · [M7.2 双人样例](duo/README.md)

## 换机接续 · M7.15 图形化学生造型

右键点击项目模式或演示里的小人，打开[造型编辑器](../../docs/screenshots/classroom/portrait-1.png)。可拖动旋转、试选发型和五官、添加眼镜、撤销和保存。[五人同排效果](../../docs/screenshots/classroom/portrait-class.png) · [使用说明](../../apps/desktop/README.md#m715-造型编辑)。点齿轮里的「退出」或 Ctrl + 右键关闭教室。

已配置环境可双击 [Windows 离线演示](../../apps/desktop/classroom-demo.cmd)。[设置](../../docs/screenshots/classroom/orca-settings.png)和[任务摘录](../../docs/screenshots/classroom/orca-summary.png)可在模拟教室中试用。演示不使用真实会话。真实项目模式在 apps/desktop 下运行 `python run.py --orca --blue --projects`，摘录默认关闭，开启后保存偏好。离线回归入口为 `python verify_classroom.py`。

[单列 11 人回放图](../../docs/screenshots/classroom/orca-fit.png)与[操作说明](../../apps/desktop/README.md)。默认单列，桌面可用高度不够时才翻页。可选 `--projects` 按项目分组，支持主动展开和保存外观。Windows 实时窗口偶发长帧已记入技术设计，暂缓排查。

### M7.10 Orca 实时角色

在 apps/desktop 下运行 `python run.py --orca --blue`。查看[接入与验证说明](../../apps/desktop/README.md#m710-orca-实时角色)和[五种动作回放](../../docs/screenshots/classroom/orca-replay.png)。真实状态已读通，点击定位已用隔离的模拟终端验证。实时轮询仍偶发 GPU 同步长帧，详见[验证记录](../../apps/desktop/README.md#验证)。

### M7.9 Windows 桌面窗口

[运行与验证范围](desktop/README.md#m79-windows-桌面窗口预研)。在 apps/desktop 目录运行 `python run.py --overlay --blue` 预览右侧透明置顶角色，左键托腮、滚轮缩放、右键退出。默认匹配屏幕显卡并使用异步指针采样。[逐帧诊断](desktop/README.md#30-帧目标与逐帧诊断)定位了混合显卡呈现等待，20 人切换指针 60 秒实测 30.000 FPS。另有[指针采样与多人透明窗口实验](desktop/README.md#指针采样与多人透明窗口)和[20 人视口原图](desktop/renders/overlay-20.png)。[窗口短测](desktop/README.md#桌面窗口开销)记录了两种情况下的 CPU、GPU 和帧率。Windows 原生区域与透明掩码已在单屏 150% 缩放下核对。[Windows 原生分层窗口](desktop/README.md#windows-原生分层窗口)已完成独立编译、位图核对和单人、20 人短测。系统全屏窗口覆盖了测试位置，桌面点击路由和混合 DPI 多屏待复测。

### M7.8 减面与同屏短测

[三档减面与高精度对照](desktop/lod/index.html) · [20 人实机画面](desktop/lod/class.png) · [复现说明](desktop/README.md#m78-减面与同屏短测)

蓝衣含桌椅从 726,708 面降至 14,795 面后，本机 20 人连续写字的帧间隔中位数从 7.472 ms 降至 1.914 ms。自动 LOD 采用 1.5 万面与 5 千面，高精度和 5 万面用于手动对照。5 千面在托腮时有可见缝隙。当前是独立 Godot 进程的渲染短测，尚未验证真实透明桌面窗口的常驻开销。

### M7.7 骨骼与换装

[两套造型动作对照](art/index.html#wardrobe) · [蓝衣三视图](desktop/renders/blue.png) · [操作与检查](../../apps/desktop/README.md)。在 apps/desktop 目录运行 `python run.py --blue`，按 C 整套换装，数字键 1 至 4 分别切换发型、服装、肤色和发夹。头颈和执笔侧接入局部骨架，颈部、翻领、圆领、肩部和袖身用顶点着色器控制变形。托腮时颈根保持稳定，手掌跟随脸颊。左臂和下半身仍为固定坐姿。

### M7.6 状态动画

[空闲与出错对照](art/index.html#rest) · [空闲三视图](desktop/renders/idle.png) · [出错三视图](desktop/renders/error.png)。在 apps/desktop 目录运行 `python run.py`，按 I 空闲、E 出错、W 托腮、D 成功。再按相同的键恢复写字。这里的按键用于验证动作，未修改发布端状态映射。

[成功与出错气泡对照](art/index.html#signals) · [成功三视图](desktop/renders/done.png)。在 apps/desktop 目录执行 `python run.py --done`，按 D 切换成功和写字。成功时举笔，头旁的灯泡闪光。出错时垂头，气泡内的乱线持续扭动。

[写字与托腮切换](art/index.html#waiting) · [透明桌面动画](../../docs/screenshots/states/waiting-desktop.webp) · [托腮三视图](desktop/renders/waiting.png)。在 apps/desktop 目录执行 `python run.py --waiting` 从等待状态开始，按 W 切换。使用下方 Windows 虚拟环境时将 python 换成 `.\.venv\Scripts\python.exe`。

M7.6 已加入空闲动作与成功、出错气泡。M7.7 以高精度模型为基线。见[M7 后续计划](../../docs/technical-design.md#m7-后续计划)。

### M7.5 第十四轮写字基线

直接用浏览器打开 [art/index.html](art/index.html)，离线即可看原图、叠图、左右分割、剪影差异与三种 AO 对照。原始[造型板](art/styles.png)选中间一列 B，按[原始三视图](art/turnaround.png)校准。[实时三视图](desktop/renders/perspective.png)和[写字动画](desktop/renders/realtime.webp)已更新至第十四轮，`views.png` 和 `write.webp` 是早期正交烘焙对照。

- 当前方案采用长焦透视、Godot Mobile 和自定义实时 SSAO。使用高精度网格，保留写字定姿，三套相机参数见[第九轮记录](desktop/README.md#第九轮透视校准)。机位已对齐头顶和落地点，造型尚未锁定。优先复查正面的手和书、侧面的眼睛和握笔、背面的发束及椅背。造型确认后再减面，PS2 时代 RPG 的面数只作参考。
- [build.py](../../apps/desktop/tools/model/build.py) 生成角色、衣领、双手和桌椅，[shirt.py](../../apps/desktop/tools/model/shirt.py) 生成连续肩袖，[export.py](../../apps/desktop/tools/model/export.py) 写网格与图集。[study.gd](../../apps/desktop/study.gd) 控制相机和动作，[clay.gdshader](../../apps/desktop/render/clay.gdshader) 负责材质和袖子变形，[ssao.gdshader](../../apps/desktop/render/ssao.gdshader) 读取当前帧深度。
- 高精度角色支持单人写字、托腮、举笔庆祝、空闲与出错。早期双人换装、窗口与十人短测用简化模型。3D 仍独立于 2D 发布。[完整决策记录](../../docs/technical-design.md#m7-godot-技术预研)按时间排列。

### 第十四轮 · 桌面写字动作

[原尺寸和放大动画](art/index.html#writing) · [双手对照](art/index.html#hands)。保留无鼻脸型和暖色光影。降低桌面、袖口和书本，调整握笔手指及铅笔倾角。含桌椅共 708,892 个三角面。

角色面朝 +Z，因此角色自己的左到右是模型的 −X 方向。正面观察时从画面右边向左写。每轮 4.8 秒，共 144 帧，八组笔画后抬腕回到行首。笔尖从网格读取，补偿肘部旋转造成的纵向偏移。检查覆盖书底与桌面高度、逐组运笔方向、纸面接触、提笔和回位。换算至 180 px 高度，横移约 14 px，抬笔约 4.4 px。

Windows 下请求 136 × 180 的原生窗口可能得到 180 × 180。新增 `--desktop` 固定渲染纹理为 136 × 180 并在启动时校验。`run.py --check` 和 `run.py --bench` 自动使用此参数。下方第九轮短测仅记录请求的尺寸，实际纹理尺寸未核验。

2026-12-19 在同一台 RTX 3050 Ti 笔记本上复测第十四轮。固定 136 × 180 渲染纹理，三次关闭 SSAO 的帧间隔中位数为 0.834、0.866、0.967 ms，开启后为 0.932、0.991、1.063 ms。开启时最高一组 P95 为 2.440 ms。仅测单人渲染帧间隔，未测透明桌面常驻功耗。

### 第十至十三轮造型复查

- 第十轮调整头发、下颌、肩袖、衣摆和握笔手。第十一轮对照三视图加宽脸颊，修圆下巴。第十二轮移除鼻尖，保留脸宽和写字定姿。
- 第十三轮收薄耳廓，把内凹移向脸颊，补足侧面额头和眉骨的弧度。材质让背光面偏暖，实时 AO 加深接触处并平滑过渡，地面阴影改为暖棕色。该轮模型含桌椅共 707,484 个三角面。
- [脸部放大](art/index.html#faces)和[三种 AO 对照](art/index.html#ao)使用本轮 Windows 实机静帧。下文性能数据来自第九轮。

### Windows x64

安装 Python 3.11 x64 和 Godot 4.5.1 Standard。以下 PowerShell 命令从仓库根目录运行，按实际解压位置修改引擎路径。推荐使用带控制台的可执行文件以查看检查日志。若 PATH 中已有 `godot`，可省略环境变量。

```powershell
$env:GODOT = 'C:\Tools\Godot\Godot_v4.5.1-stable_win64_console.exe'
Set-Location apps/desktop
py -3.11 -m venv .venv
.\.venv\Scripts\python.exe -m pip install --only-binary=:all: -r requirements.txt
.\.venv\Scripts\python.exe run.py --check
.\.venv\Scripts\python.exe run.py
```

启动脚本首次生成 `dense.bin`，建模代码更新后自动重建。强制重建用 `run.py --rebuild`。拖动旋转，空格暂停，Esc 退出。模型和预览无需 Flutter、Configura 或编排器。Git 不包含 Godot、虚拟环境、生成的模型和缓存。

也可把解压后的两个 exe 放在仓库根目录的 `.tools` 下。启动器依次检查 GODOT、PATH 和本地工具目录。[macOS 使用方法](desktop/README.md#运行)。

### Windows 单人写字实测

2026-12-18，基于 ff6ebe8，Python 3.11.18、Godot 4.5.1 Standard、Mobile / Vulkan 1.3.280、RTX 3050 Ti Laptop GPU。重建得到 697,920 个三角形（含桌椅）。144 个姿势通过，180 px 高度下笔尖接触最大误差 0.028 px。

使用相同机位分别以 `--ssao` 和 `--no-ao` 输出三视图。按 RGB 三通道均值计算，打开 SSAO 后正、侧、背分别有 147,548、153,661、120,679 个像素变暗至少 3 级。与仓库 perspective.png 相比，开启 SSAO 时各视角的平均绝对亮度差为 0.426、0.463、0.468（0–255）。这项对照用于排查深度采样失效，造型仍需人工复核。

在 apps/desktop 目录运行 `.\.venv\Scripts\python.exe run.py --bench`。单人 136 × 180，两个模式都关闭烘焙 AO 和 MSAA，使用 2 倍渲染缩放。每组独立启动，解除帧率限制并请求关闭垂直同步，预热 48 帧，记录 288 帧。第二轮先测开启。

| 轮次 | 关闭 SSAO 中位数 / P95（ms） | 开启 SSAO 中位数 / P95（ms） |
| --- | --- | --- |
| 1 | 0.764 / 1.370 | 0.716 / 1.221 |
| 2 | 0.633 / 0.878 | 0.610 / 1.201 |
| 3 | 0.668 / 1.247 | 0.779 / 1.488 |

连续渲染结束信号的间隔在两组间有重叠，无法分离 SSAO 的 GPU 耗时。尚未测核显、透明窗口交互、多人高精度角色或长期功耗。窗口审计和桌面短测仍沿用 macOS 环境。

## 开源复用筛选

| 候选 | 可复用范围 | 本轮判断 |
| --- | --- | --- |
| [Configura](https://github.com/Team-Figoose/Configura/tree/0a7b08b74a5a7e684d3242cf3f1140cffed023cb/addons/Configura) | 选项资源、外观状态、部件切换、Blend Shape 和编辑器工具 | **优先验证**。[插件 MIT](https://github.com/Team-Figoose/Configura/blob/0a7b08b74a5a7e684d3242cf3f1140cffed023cb/addons/Configura/LICENSE.txt)。运行时子集已实测。换装需要明确旧部件的释放责任。 |
| [V-Sekai godot-vrm](https://github.com/V-Sekai/godot-vrm) | 导入已有 VRM 人形、骨骼映射和表情 | 有 VRM 资产时作为导入备选。换装槽位仍需约定。[插件和示例的许可分别列出](https://github.com/V-Sekai/godot-vrm/blob/e15199f980064028bfa4fbee5e70dddb82dd55c3/LICENSE)。 |
| [Humanizer](https://github.com/NitroxNova/humanizer) | MakeHuman 体系、人体形变和服装适配 | 若需要连续改变体型再评估。[仓库采用 AGPL-3.0](https://github.com/NitroxNova/humanizer/blob/21323ee75b520419f305ee042fcdb8d5c0a63f7c/LICENSE)，引入产品前需单独评估发行条件。 |
| [Kickdot](https://github.com/graphnode/kickdot) | 基于 Synty Sidekick 内容的部件和配色编辑 | 项目标注 Godot 4.7+，需自备 Sidekick 内容。暂不绑定特定资产库。 |
| [gd-character-creation](https://github.com/Flynsarmy/gd-character-creation) | 角色形变、发型和编辑器示例 | 服装仍列在上游待办，暂不承担整套换装。 |

除 Configura 外均为源码或文档调研。这里的代码许可不代表模型、动画、纹理和字体可以随包发布。正式引入前按资源记录来源、版本、修改与再分发条件、署名要求。当前仓库没有打包上述插件或示例资产。

## Configura 初步探针

macOS 26.5.1 / Apple Silicon，Godot 4.5.1 Standard，Configura 提交 `0a7b08b`。在临时工程加载原始脚本，用带一个骨骼权重的三角形代表衣服、头发和脸，使用一个形变通道、一根手臂骨和一段旋转轨道。以下是无窗口运行时的断言结果。

| 问题 | 观察结果 | 工程含义 |
| --- | --- | --- |
| 同一动作能否错开播放 | 同一个 Animation 资源在两名成员身上分别取 0.25 秒和 0.75 秒，骨骼旋转分别为 22.5° 和 67.5° | 共享只读动作，播放状态按成员隔离 |
| 同款校服是否会串脸 | 上衣引用同一 Mesh，两人发型节点不同，脸部形变权重分别为 0.25 和 0.75 | 可共享几何，形变权重留在实例 |
| 能否直接换衣 | [CreatorManager](https://github.com/Team-Figoose/Configura/blob/0a7b08b74a5a7e684d3242cf3f1140cffed023cb/addons/Configura/runtime/creator_manager.gd) 的预览切换留下 B 一件。探针借用了内部字段跳过 UI | 证明该切换逻辑可用，未验证完整编辑器。产品避免依赖私有字段 |
| 重复加载整套配置会怎样 | [CharacterStateApplier](https://github.com/Team-Figoose/Configura/blob/0a7b08b74a5a7e684d3242cf3f1140cffed023cb/addons/Configura/character_state_applier.gd) 再次应用后，骨架子节点从 3 增至 6，旧上衣仍存在 | 将它用于空角色装配。更新时需要管理已挂载的部件 |
| 能否换装并保留动作 | 保留骨架与播放器，清理测试件后重新装配 10 次，每次都是 3 个部件，播放位置仍为 0.25 秒，另一人的上衣不变 | 给可替换节点单独建索引。真实角色不能遍历删除所有网格 |

Configura 无窗口探针没有验证人体蒙皮质量、衣服穿插、坐姿接触、动画混合、透明窗口、GPU 性能或跨平台导出。测试中的固定时间取样也没有证明实时换装无卡顿。

### 复现

需要 Git、可访问 GitHub 的网络和 Godot 4.5.1 标准编辑器可执行文件。在仓库根目录运行以下命令。

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot bash experiments/godot_m7/run_probe.sh
```

如果 `godot` 已在 PATH 中，可省略环境变量。[脚本](run_probe.sh)按提交号获取 Configura 的脚本、图标与许可，在临时工程运行 [probe.gd](probe.gd)，退出后清理。无需登录编排器，不读取用户会话。日志中 `OBSERVE` 记录重复加载行为，`PASS` 表示断言通过。

## 建议的实现边界

1. **项目与成员**。保持现有来源、项目和会话身份规则。学生外观由项目服装、成员选择和临时动作三层组成。项目配置更新时只刷新该项目对应的服装槽位。成员换发型不触碰服装和任务状态。持久化稳定的选项 ID 和数据版本，由本地目录映射到资源，避免直接持久化插件数组下标或接受外部场景路径。2D 设置保持原样，未建立映射的 3D 部件用独立默认值。
2. **骨架与动作**。先约定一套 rest pose、骨骼名和桌椅锚点。使用 Godot 的 [AnimationTree](https://docs.godotengine.org/en/4.5/classes/class_animationtree.html) 做过渡，AnimationLibrary 保存共享动作，实例持有独立播放器和状态机。衣裤绑定同一骨架，刚性眼镜等挂在 BoneAttachment3D，五官用部件或 Blend Shape。预设眼型和眨眼、表情通道分开。跨骨架资产再验证 [BoneMap 重定向](https://docs.godotengine.org/en/4.5/tutorials/assets_pipeline/retargeting_3d_skeletons.html)。写字笔尖、托腮手掌优先用接触点测试，必要时再加局部 IK。
3. **编排器**。第一步用固定测试快照。业务接入时先尝试从 [Dart 适配器](../../apps/legacy/lib/sources.dart) 提取无 Flutter 依赖的本地子进程，复用版本检查、单选、重试、跳转复核与三套协议。现有 [linked_adapter.dart](../../apps/legacy/lib/linked_adapter.dart) 依赖 Windows MethodChannel，需将打开链接和唤起应用抽到平台接口。用标准输入输出交换带协议版本的快照、会话 ID 和跳转回执，切换时丢弃旧请求，父进程退出时回收子进程。若双进程的签名、包体和驻留成本不能接受，再比较原生移植。此处是候选方案。
4. **桌面窗口**。单独测试 Godot 独立透明主窗口，避免先引入 Flutter 嵌入和跨引擎逐帧传图。先用正交相机和几何代理验证真实显示尺寸。[Godot 的窗口穿透接口](https://docs.godotengine.org/en/4.5/classes/class_displayserver.html#class-displayserver-method-window-set-mouse-passthrough) 接受一个多边形。多排学生、桌腿空隙、独立气泡不应被一个大包围框挡住。优先用两个不相连的区域测试，若不足再评估沿用 macOS 和 Windows 的原生命中策略。

## 实测进度

- **M7.1 桌面窗口**。macOS 单屏下两档缩放的 16 次点击均到达预期窗口。静止指针下的目标随手部移动正确切换。详见[复现与限制](window/README.md)。后续补测快速点击、切换主屏和 Windows。
- **M7.2 双人共用动作**。自制 GLB 双人实例共用五段动作，10 次同步换装通过，120 和 180 px 已检查。详见[运行方式和接触误差](duo/README.md)。后续仍需验证肘部支撑、软蒙皮与过渡。
- **M7.3 运行成本**。已记录 1 人与 10 人静止、分步及连续写字时的 CPU、RSS、唤醒和应用帧间隔。GPU 计数不可用。详见[数据和构建差异](bench/README.md)。

## M7.4 路线选择

| 路线 | 当前安排 | 判断依据 |
| --- | --- | --- |
| Flutter 2D | 继续发布 | 已有完整外观、会话、设置和窗口交互 |
| Godot 实时 3D | macOS 样例优先用 Mobile + Metal | 可共享动作和独立换装。原生 Metal 降低了 CPU 开销，但要复核内存、耗电与穿透 |
| 离线生成分层素材 | 作为备选 | 能复用 2D 展示层，需处理多角度遮挡、部件组合和图集大小 |

### 造型探索

[对比页](art/index.html)可直接用浏览器打开，支持约 120、180、320 CSS 像素。以[原版绿衣同学](../m0/preview.png)为参考生成的静态概念图保留在页面下方，B 方案已进入建模验证。上排写字，下排托腮。桌牌留空，正式样例需加入项目名。

- A 描边卡通保留原版轮廓，小尺寸下容易分清笔、手和桌腿。
- B 哑光手办强调头发与脸的体积，托腮时手掌和脸的分界偏弱。
- C 低多边形木雕的切面突出，缩小后需要检查脸部明暗是否影响读表情。

已选定中间一列 B 哑光手办作为建模基准。3D 样例采用浅鼻尖，保留项目统一服装、成员独立发型和五官。首个样例为绿衣同学写字。样例先验证一名角色的写字、托腮和举完成卡，在明暗两种桌面下检查轮廓、接触和名牌。再扩到十人，测导出包的 CPU、GPU、内存、唤醒和点击穿透。

## M7.5 首个手办样例

[Godot 实际渲染与旋转预览方法](../../apps/desktop/README.md) · [参考与实机叠加对比](art/index.html) · [建模三视图参考](art/turnaround.png)

[写字循环](desktop/renders/realtime.webp)和三视图共用高精度模型。先按参考图确认脸宽、侧面坐姿和后颈，再考虑减面。头、眼睛和执笔前臂按部件运动。完整骨架、Configura 换装和十人性能仍需验证。
