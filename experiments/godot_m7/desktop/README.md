# M7 桌面渲染与性能实验归档

这里保留造型校准、桌面透明窗口和减面试验的历史基线。文中的性能数据与环境对应当时的版本。当前实现见[软件架构](../../../docs/architecture.md)，运行方式见[桌面开发说明](../../../apps/desktop/README.md)。

[造型对照页](../art/index.html)使用 `renders/` 的参考帧。[减面对照页](lod/index.html)使用 `lod/` 的图片和测试结果。逐帧测量记录在 `profiles/`。以下复现命令默认在 `apps/desktop` 运行，新预览与基准写入 `generated/previews/`，不覆盖历史基线。

补充参考图包括[正交剪影](renders/silhouette.png)、[桌面尺寸截图](renders/desktop.png)和[减面正视图](lod/front-180.png)。

## M7.9 Windows 桌面窗口预研

在 `apps/desktop` 按下文准备 Python、Godot 和减面依赖，然后运行以下命令。预览仅使用本地动作，不读取 Agent 数据或更改开机启动设置。

```powershell
.\.venv\Scripts\python.exe run.py --lod auto --check
.\.venv\Scripts\python.exe run.py --overlay --blue
.\.venv\Scripts\python.exe -m tools.bench.audit_windows
```

窗口默认按主屏可用区靠右、垂直居中。可加 `--monitor 0` 指定从 0 开始的显示器编号。窗口不主动取得键盘焦点。鼠标指向角色时，左键切换写字和托腮，滚轮缩放，右键退出。可用 `--done`、`--idle` 或 `--error` 指定初始动作。逻辑高度默认 180，按所在屏幕 DPI 转为实际像素，自动选择 1.5 万或 5 千面。

### 30 帧目标与逐帧诊断

桌面预览默认用异步指针采样，窗口外停止读回。启动器通过 Windows 查询当前显示适配器，与 Godot 自己列出的 Vulkan 设备名称匹配。仅在单一活动适配器且名称唯一时自动选择，其他情况沿用引擎选择。结果按后端缓存在 `.godot/display_gpu_<driver>.json`，换驱动后若顺序变化可删除缓存重测。可用 `--gpu-index N` 覆盖，这台机器 #0 是 RTX 3050 Ti，#1 是直接连接内屏的 Intel Iris Xe。发布版启动器也会匹配活动显卡，每次启动时重新检测。

```powershell
.\.venv\Scripts\python.exe -m tools.bench.overlay_bench --students 20 --async-hit --cycle --trace .godot/auto.csv --seconds 60
.\.venv\Scripts\python.exe -m tools.bench.overlay_bench --students 20 --async-hit --cycle --trace .godot/discrete.csv --seconds 20 --gpu-index 0
```

`--cycle` 每 2 秒在窗外、头部和透明角落间模拟移动，不操作系统鼠标。去掉 `--seconds` 可按 30、60、不限帧、30 分段排查。命中测试脚本仍保留无参数的旧多边形基线，复测当前预览需给 overlay_bench.py 加 `--async-hit`。每轮预热 1.5 秒，记录到完整帧结束。以下均为同机 Vulkan、关闭垂直同步、每人 1.5 万面。单人 204 × 270，多人 680 × 720。

| 逐帧数据 | 帧数 | 平均 FPS | 帧间隔 P99 | 最长帧 | 超过 50 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| [独显 20 人切换 20 秒](profiles/rtx20.csv) | 492 | 24.462 | 403.89 ms | 429.96 ms | 11 |
| [核显 20 人切换 60 秒](profiles/cycle60.csv) | 1801 | 30.000 | 34.55 ms | 35.23 ms | 0 |
| [核显 20 人固定指针 60 秒](profiles/async60.csv) | 1800 | 30.000 | 34.47 ms | 34.92 ms | 0 |
| [核显单人切换 15 秒](profiles/solo.csv) | 451 | 30.000 | 33.68 ms | 33.88 ms | 0 |

[逐帧计时](../../../apps/desktop/overlay/frame_trace.gd)按相邻 process_frame 的墙钟间隔计算，CSV 用微秒。其后四段分别从 process_frame 到 frame_pre_draw、到 frame_post_draw、窗口处理、到下一个 process_frame。最后一段含限帧等待和其他引擎工作。末两列是视口 CPU/GPU 计时，可与上述区间重叠，不应相加。这些是引擎帧间隔，未测量屏幕实际扫描输出。

独显组的 11 次长帧均落在绘制段，单帧 379–430 ms，合计超出 33.33 ms 预算 4.08 秒。另一次在独显上用 CDB 对本次实验的 Godot 主线程采样，两次捕获 NVIDIA nvoglv64 → DXGI → D3D11 / Intel igd10um64xe → NtGdiDdDDIWaitForSynchronizationObjectFromCpu。结合内屏连接和换卡对照，长停顿定位在混合显卡呈现路径的同步等待。底层驱动为何等待仍未确认。切 D3D12 也观察到长帧。核显组 20 人切换时 GPU 视口中位 12.22 ms，窗口回调中位 0.074 ms。系统全屏窗口覆盖了桌面，仍需在可见桌面复验。

另一个独立问题是窗口多边形裁剪，在同一核显上强制每帧更新时单人约 13.85 FPS、20 人约 7.55 FPS。用 `run.py --overlay --polygon` 对照[原窗口实验](../../../apps/desktop/overlay/windows_overlay.gd)。进入窗口外扩 96 逻辑像素的矩形后启用精确区域，离开外扩 144 逻辑像素的矩形后取消裁剪并开启整窗鼠标穿透。远处只检查指针和窗口布局，不再读回画面或生成轮廓。快速跳入并立刻点击可能早于下一帧的恢复。加 `--always-precise` 可固定精确区域做对照。桌面预览关闭垂直同步，保留 30 帧上限。

精确模式每帧读取本窗口的透明通道，把 Alpha 至少为 32/255 的连续区间组成窗口区域。Godot 的 [Windows 实现](https://github.com/godotengine/godot/blob/4.5.1-stable/platform/windows/display_server_windows.cpp#L1845-L1868) 用奇偶填充生成原生区域，因此桌腿间隙和气泡可以分离。区域也会裁掉低透明度的阴影。切换时极淡阴影可能有差异。

![蓝衣角色在 150% 缩放下的透明视口原图，204 × 270，系统合成前](renders/overlay-blue.png)

### 本机验证范围

Windows 单屏 2560 × 1600，工作区 2560 × 1528，144 DPI（150%）。小窗口为 102 × 135，常规窗口为 204 × 270，分别命中 5 千和 1.5 万面档。[自动检查](../../../apps/desktop/tools/bench/audit_windows.py)核对窗口位置、置顶、免激活、DPI、八个阶段的远近切换。六个精确阶段逐像素比对透明掩码，36 个抽样点覆盖透明角落、头部、桌面、桌腿、腿间空隙和气泡出现与消失。测试不移动指针、不发送点击、不截取其他应用画面。

两个远离阶段确认原生裁剪已解除、未读回画面（不含审计取样），窗口对 WM_NCHITTEST 返回 HTTRANSPARENT。相同姿势切换前后视口 RGBA 一致。六个精确阶段均被系统全屏窗口覆盖，`WindowFromPoint` 未能验证桌面路由。真实点击穿透、系统合成后的透明效果及混合 DPI 多屏仍待实测。看到 `INCOMPLETE` 时不能据此判定相应项目已通过。

### 桌面窗口开销

下列早期短测使用 RTX 3050 Ti。复现时本机需加 `--gpu-index 0`。

在自动 LOD 检查后，分别运行 `python -m tools.bench.overlay_bench` 和 `python -m tools.bench.overlay_bench --far`。两组在窗口内和窗口外 256 逻辑像素处模拟指针位置，不移动实际鼠标。蓝衣写字 204 × 270，预热 3 秒，计时 18 秒，CPU 以一个逻辑核为 100%。

| 模拟位置 | 帧/秒 | CPU | 工作集 MiB | GPU 最忙引擎 | 区域回调中位数 | 读回 / 提交次数 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 靠近 | 20.36 | 79.69% | 327.9 | 6.17% | 2.458 ms | 367 / 364 |
| 远离 | 25.62 | 9.11% | 304.2 | 2.80% | 0.056 ms | 0 / 0 |

远离的另一次测试为 24.10 帧/秒、11.63% 单核。开启垂直同步的远离组在此遮挡环境下仅 6.99 帧/秒，未计入上表。这里测量的是整个进程，无法仅据差值区分窗口消息、驱动和脚本开销。实际桌面未遮挡时仍需复测。

#### 指针采样与多人透明窗口

用 `python run.py --overlay --blue --point-hit` 试用指针模式。窗口外不读回，窗口内仍同步取回整张视口图，只判断当前指针处的 Alpha 是否达到 32/255。命中状态改变时才切换整窗穿透，不再裁剪透明阴影。自动检查额外模拟 7 个指针位置，核对像素与窗口返回的 HTCLIENT 或 HTTRANSPARENT，包括同一位置气泡出现和收回。指针快速移动可能有一帧延迟，跨应用点击未验证。

运行 `python -m tools.bench.overlay_bench --students 20 --point-hit --save generated/sample.png` 保存预热结束时的透明视口。人数可选 1、3、10、20，改用 `--far` 测无读回。多人共用窗口、网格和图集，各自更新骨骼、材质与书写进度。多人仅用于性能实验，尚无独立点击动作。测试固定模拟指针在第一人头部，不改变系统鼠标位置。

| 人数和模式 | 物理像素 | 帧/秒 | CPU 单核 | GPU 最忙引擎 | 工作集 MiB | 动画中位 ms | 读回中位 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 指针 | 204 × 270 | 25.65 | 11.95% | 29.29% | 303.9 | 0.180 | 4.822 |
| 3 指针 | 408 × 180 | 26.11 | 11.66% | 21.09% | 305.0 | 0.322 | 5.689 |
| 10 指针 | 680 × 360 | 24.94 | 18.42% | 21.31% | 307.1 | 0.678 | 11.752 |
| 20 指针 | 680 × 720 | 25.53 | 18.87% | 31.58% | 312.8 | 1.049 | 14.955 |
| 20 远离 | 680 × 720 | 25.88 | 17.13% | 27.38% | 313.1 | 1.278 | 无 |

单人按 180 逻辑像素，多人按每人 120 逻辑像素，在本机均选 1.5 万面。读回耗时含等待 GPU 的时间，不能直接算作 CPU 运算或预期帧率收益。各组是遮挡环境下的短测。

[20 人单窗透明渲染原图](renders/overlay-20.png)

#### 异步指针采样

用 `python run.py --overlay --blue --async-hit` 试用。用 `python -m tools.bench.overlay_bench --async-hit --students 20` 复测，将人数改为 1 可对照单人。使用 Godot [texture_get_data_async](https://docs.godotengine.org/en/4.5/classes/class_renderingdevice.html#class-renderingdevice-method-texture-get-data-async) 读取整张视口，在最新完成的画面上查询当前指针。下表的请求和回调延迟都取中位数，回调延迟包含多帧排队时间。

| 人数 | 请求耗时 | 回调延迟 | 画面滞后中位 / P95 | 帧/秒 | CPU 单核 | GPU 最忙引擎 | 工作集 MiB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 0.058 ms | 66.58 ms | 2 / 2 帧 | 25.62 | 10.99% | 3.61% | 305.5 |
| 20 | 0.061 ms | 66.62 ms | 2 / 2 帧 | 24.83 | 19.75% | 14.07% | 315.4 |

20 人同步读回的调用耗时为 14.955 ms，异步请求只占用约 0.061 ms，但总帧率和进程 CPU 未显示改善。测试时系统窗口遮挡了桌面，不能由此推断未遮挡时的效果。两种方式传输的图像大小相同。上述为独显早期短测，当前核显复测见前文。

指针进入时没有缓存，先同步取图。离开、尺寸变化和气泡展开程度改变时清空缓存，丢弃过期回调。最多同时等待 5 个请求，画面超过 6 帧或格式不兼容时使用同步采样。10 个异步测试阶段检查当前鼠标坐标、气泡显隐、缩小至 5 千面、移出和重入。气泡显隐最初晚两帧，修正后在两个跳变测试的首帧均命中正确。其他连续运动边缘仍可能滞后，跨应用点击仍待实测。

#### Windows 原生分层窗口

在 Windows x64 上安装 Visual Studio 的 C++ x64 工具和 Windows SDK，使用 Godot 4.5.1。先按上文准备模型。关闭正在使用该 DLL 的预览后，在 `apps/desktop` 执行以下命令。

```powershell
.\.venv\Scripts\python.exe -m windows.build_layered
.\.venv\Scripts\python.exe -m tools.bench.audit_windows --layered
.\.venv\Scripts\python.exe -m tools.bench.overlay_bench --layered --students 20
.\.venv\Scripts\python.exe run.py --overlay --blue --layered
```

[构建脚本](../../../apps/desktop/windows/build_layered.py)让本机 Godot 导出接口头文件，调用 MSVC 编译 [GDExtension](../../../apps/desktop/windows/layered.cpp)。所有构建产物放在被忽略的 `.godot/native` 下，清理缓存后需要重建。普通预览不加载扩展。

实验复用 Godot 主窗口及输入循环。每帧同步取回 RGBA，转换为[预乘 BGRA](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/ns-wingdi-blendfunction)，提交给 UpdateLayeredWindow。沿用 32/255 命中阈值，低于阈值的像素完全透明。依赖 [Windows 分层窗口](https://learn.microsoft.com/en-us/windows/win32/winmsg/window-features#layered-windows) 的透明像素命中行为，不设置多边形或整窗穿透。

| 人数 | 像素 | 帧/秒 | CPU 单核 | GPU 最忙引擎 | 工作集 MiB | 读回中位 ms | 转换及提交中位 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 204 × 270 | 26.73 | 11.81% | 32.43% | 304.6 | 4.548 | 0.450 |
| 20 | 680 × 720 | 25.37 | 23.48% | 38.90% | 316.6 | 13.849 | 2.730 |

本机检查了两档 LOD 和气泡显隐共 4 张提交位图。Python 独立计算预乘 BGRA，整张位图校验值与原生缓冲区一致。24 个透明度抽样点、置顶、免激活、分层属性和无裁剪区域检查通过。系统全屏窗口覆盖了测试区域，未验证最终桌面合成和跨应用点击穿透。该方案移除了逐帧构建窗口轮廓的成本，但鼠标远离时也必须提交图像。20 人时 CPU 高于指针采样，保留作对照，默认策略不变。

#### 早期逐帧和隔帧对照（a311ac5）

先运行上面的自动 LOD 检查，再用 `python -m tools.bench.overlay_bench` 测每帧提交，`python -m tools.bench.overlay_bench --alternate` 测隔帧提交。两组都持续写字，每帧读取透明度并计算轮廓。隔帧提交仅用于测试，会让显示裁剪和点击区域短暂落后于动作。

本机蓝衣 204 × 270，30 帧上限，预热 3 秒后统计 18 秒。CPU 按单个逻辑核计，进程工作集取 Windows 性能计数器采样结束时的值。GPU 取该进程每次采样最忙引擎的利用率再求平均。系统指标在计时区间内取 10 次计数器样本。

| 提交频率 | 帧/秒 | CPU（单核） | 工作集 MiB | GPU 最忙引擎 |
| --- | ---: | ---: | ---: | ---: |
| 每帧 | 21.22 | 82.05% | 326.9 | 6.81% |
| 隔帧 | 29.96 | 63.24% | 308.7 | 17.67% |

每帧提交时，写字动画更新中位数 0.072 ms，读回 0.287 ms，扫描 0.916 ms，提交 1.221 ms。命中区更新整体从逐像素脚本扫描的 4.059 ms 降至 2.428 ms。计时仅覆盖脚本调用边界，不包含后续引擎、驱动和窗口消息处理。最忙线程占单核 75.62%，具体热点仍需调用栈采样。窗口被覆盖可能影响调度，短测不代表可见桌面上的长期资源占用。

## M7.8 减面与同屏短测

[可切换尺寸的对照页](lod/index.html) · [20 人同屏](lod/class.png) · [原始数据](lod/bench.json)

按一名学生实际显示的角色、服装、桌椅和道具统计，排除备用服装、变形目标、地面阴影和全屏遮蔽。下表后三列为三轮帧间隔中位数的中位数，单位为毫秒。

| 档位 | 绿衣三角形 | 蓝衣三角形 | 1 人 | 10 人 | 20 人 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 高精度 | 708,084 | 726,708 | 0.810 | 3.899 | 7.472 |
| 5 万 | 45,648 | 49,920 | 0.487 | 1.274 | 2.575 |
| 1.5 万 | 13,607 | 14,795 | 0.450 | 1.295 | 1.914 |
| 5 千 | 4,632 | 4,992 | 0.444 | 1.208 | 1.768 |

Windows，RTX 3050 Ti Laptop，Godot 4.5.1 Mobile / Vulkan。每人 136 × 180，单视口，2 倍 3D 渲染比例与实时 SSAO。蓝衣角色共享网格和图集，独立驱动骨骼与材质，错开写字进度。每次重启 Godot，关闭垂直同步和限帧，预热 48 帧，采样 144 帧。三轮中第二轮反转档位顺序。按相邻 frame_post_draw 计时，截图在采样后保存。结果反映本机渲染吞吐，不能推算透明窗口、输入穿透、真实状态更新或常驻功耗。

桌面自动 LOD 保留 1.5 万面和 5 千面。用 `python run.py --lod auto --blue` 打开普通预览，按 L 依次切到固定 5 千、固定 1.5 万和自动。视口高度 ≤135 px 时切到 5 千面，≥155 px 时切到 1.5 万面，中间沿用当前档，初始优先 1.5 万面。两档共用骨骼、材质、图集和托腮接触点，切换时保留张掌程度与动画进度。`--lod auto --check` 包含两套造型共 192 次切换检查。

高精度和 5 万面保留作手动对照。5 千面在发梢、衣领、鞋底和手指处有明显棱角，托腮时接触锚点重合也可能出现掌心与脸颊之间的可见缝隙。上表为固定档渲染短测，未开启 Windows 窗口轮廓更新。

### 复现减面

先按下文准备 Python 环境和 Godot。本轮使用 Node.js 24。在 `apps/desktop` 执行以下命令。

```sh
npm ci --ignore-scripts
python run.py --lod 15000 --blue --check
python run.py --lod 15000 --blue
python -m tools.preview.lod_preview
python -m tools.bench.lod_bench
```

首次指定 `--lod` 时自动从 dense.bin 生成三个独立模型。也可运行 `node tools/model/lod.mjs` 重建。预览脚本需要 img2webp，会重建 120、180 和 320 px 的蓝衣写字与托腮对照。基准脚本请在导出结束后单独执行。重新测量会覆盖 `generated/previews/lod/` 中的上次测量结果。

[lod.mjs](../../../apps/desktop/tools/model/lod.mjs) 按图集网格重采样脸部、头发、鞋、衣领等曲面，用 [meshoptimizer](https://github.com/zeux/meshoptimizer/tree/master/js) 简化桌椅、袖身、铅笔和执笔手。笔尖保留首圈顶点。简化手部时把张掌位置一起计入误差，两种手型共用索引。所有档位沿用原始法线与遮蔽图集。模型生成后仍应配合 `--check` 检查接触和动作，再用对照页查看轮廓。

## M7.7 骨骼与换装 · 哑光手办

[动作对照](../art/index.html#wardrobe) · [蓝衣三视图](renders/blue.png) · [蓝衣动画](renders/blue-reel.webp) · [绿衣动画](renders/green-reel.webp) · [透明桌面](renders/blue-desktop.webp)

在 `apps/desktop` 运行 `python run.py --blue` 预览蓝衣造型。按 C 切换整套造型，数字键 1 换发型、2 换衣服、3 换肤色、4 开关花朵发夹。可与 W、D、I、E 组合使用，暂停时也能换装。使用 `python run.py --export-wardrobe` 重建三视图、4.8 秒转台、三段 19.2 秒动画和五组同帧对照图，依赖 img2webp。

[student_rig.gd](../../../apps/desktop/render/student_rig.gd) 使用 Godot Skeleton3D 的根、颈、头、右上臂、右前臂、手和袖口七个节点。动作先换算到父骨骼的局部坐标，再从骨骼姿势驱动刚性部件。袖身沿用顶点着色器混合，张掌沿用变形目标。左臂和下半身仍保持坐姿，未做全身蒙皮。

颈骨以领口内的颈根为支点，分担头部旋转的 58%。颈部网格下端固定，上端逐渐跟随颅底。两套衣领与肩部使用同一颈骨的不同权重，领缘跟随较多，门襟下端保持固定。托腮时手掌沿脸颊接触点的轨迹移动，避免头部绕手掌转动时拉长脖子。

蓝衣沿用短发底模并增加双丸子头，花朵随头部一起转动。[白色娃娃领](renders/blue-turntable.webp)沿前襟、两侧肩部和后颈连续建模，两个圆瓣收在蝴蝶结上方。娃娃领、蝴蝶结和纽扣替换原翻领，衣身、袖口和肤色通过材质切换。新增部件在烘焙后加入，使用实时 SSAO 查看接触阴影。绿衣造型含桌椅共 708,084 个三角形，蓝衣为 726,708 个，两套部件全部载入为 737,972 个，均不计地面和隐藏的张掌变形目标。

`python run.py --check` 比较两套造型在 576 帧中的头、手、笔和发饰变换，检查 16 种部件组合及原有动作。颈部检查另覆盖两套造型、五种动作共 1,440 帧，核对颈根、颅底距离、领口驱动和托腮接触。检查不覆盖全网格碰撞。对照页的动作按钮使用相同帧号的 PNG，浏览器独立播放的 WebP 可能有起播时间差。

## 空闲与出错

[对照预览](../art/index.html#rest) · [空闲侧面](renders/idle-side.webp) · [出错侧面](renders/error-side.webp)

在 `apps/desktop` 执行 `python run.py --idle` 或 `python run.py --error`。按 I 空闲，按 E 出错，再按相同的键继续写字。两种动作都把笔横放在书页前沿，右手掌心向下搭在纸上。空闲时抬头左右看，出错时垂头、皱眉、闭眼轻摇头，气泡内的乱线持续扭动。表情变形仅作用于头部材质。动作由本地按键切换，未接入工作区状态。

用 `python run.py --export-idle` 和 `python run.py --export-error` 分别重建正面、侧面、透明桌面动画和三视图。`python run.py --check` 对两种动作共检查 288 帧和 464 个过渡采样点，覆盖腕部连接、笔的停放、头部方向、循环衔接和恢复写字的位置。

## 成功与出错气泡

[对照预览](../art/index.html#signals)里的气泡由 [status_bubble.gd](../../../apps/desktop/render/status_bubble.gd) 在 Godot 的 2D 层绘制，按 136 × 180 桌面尺寸缩放，转动视角时保持朝向屏幕。成功时灯泡光芒伸缩，星光交替闪烁。出错时用一条连续曲线改变绕圈和交点的位置。气泡随姿势弹出和收回，仅在显示时启用 2D 抗锯齿。

## 完成待查看

[正面](renders/done-cycle.webp) · [侧面](renders/done-side.webp) · [透明桌面](../../../docs/screenshots/states/done-desktop.webp) · [三视图](renders/done.png)

用 `python run.py --done` 预览。按 D 抬头举笔，头旁弹出闪光灯泡气泡，再按 D 回到原来的书写位置。按 W 切换托腮，两个动作之间先回到写字姿势。空格暂停时可直接切换定姿。这是本地动作预研，尚未绑定工作区状态。

举笔时上臂绕肩转动，肘部随之抬起。前臂、手和笔共用肘部支点。[斜侧面](renders/done-oblique.png)可查看整条手臂的轮廓。`python run.py --export-done` 导出三视图、斜侧面和三段动画。`python run.py --check` 检查举笔时的肘部角度、腕部连接、气泡状态和画幅、四次往返及成功转托腮。

## 托腮等待

[正面](renders/waiting-cycle.webp)和[侧面](renders/waiting-side.webp)切换动画均为 288 帧、9.6 秒。[桌面原尺寸](../../../docs/screenshots/states/waiting-desktop.webp)为 136 × 180 透明背景，144 帧、4.8 秒。[三视图](renders/waiting.png)与写字基线沿用同一组相机。

在 `apps/desktop` 使用配置好依赖的 Python 执行 `python run.py --waiting`。按 W 放笔托腮或继续写字，过渡约 0.94 秒。空格暂停时按 W 可直接切换定姿。使用 `python run.py --export-waiting` 重建四个预览文件，需要 img2webp 在 PATH 中或设置 IMG2WEBP 指向可执行文件。

双手的掌根向袖内延伸，前臂末端加厚，袖口收窄。右手转腕时先绕前臂轴转动，再向脸颊弯曲。袖口与袖身末端共用腕部支点，跟随掌根倾斜，保留手腕独立旋转的余量。检查覆盖写字和托腮各 144 帧及四次往返的 232 个过渡采样点，核对腕部轴线、袖口与袖身的变换以及手部顶点是否进入袖口。

放笔后右手从握笔形态逐渐张开，掌心朝向脸颊，指尖向上。手掌和袖口共享腕部锚点。头部绕颈根轻摆，掌心跟随脸颊，重新执笔时手指合拢。运行 `python run.py --check` 检查两个循环、掌心朝向、支撑点重合、腕部连接、铅笔停放和四个不同书写时刻的往返切换。支撑点检查不覆盖整张网格的碰撞。状态由本地按键触发。

实时三视图和写字动画已用 M7.6 的腕部模型在 Windows / Vulkan 上重建。[原尺寸透明动画](../../../docs/screenshots/states/desktop.webp)为 136 × 180，[放大版](renders/realtime.webp)为 408 × 540。见[实测与复现步骤](../README.md)。

[三视图叠加比较](../art/index.html) · [透视实时三视图](renders/perspective.png) · [正交烘焙三视图](renders/views.png) · [正面](renders/front.png)和[斜侧面](renders/angle.png)来自 Godot 4.5.1 Mobile / Metal 的独立 3D 视口。另有高 [120](renders/tiny.png) 和 [180](renders/small.png) 像素的透明视口。设计参考为[方案 B](../art/styles.png)和[三视图](../art/turnaround.png)，两张参考图均为生成的概念图。引擎无需读取任何参考图或截图。

## 造型确认

[写字循环](renders/realtime.webp)长 4.8 秒，共 144 帧。三视图、旋转和动画都使用同一个高精度模型。对照页默认叠加实时透视图与参考图，可切换左右分割或[引擎剪影](renders/perspective-mask.png)差异，分别放大正、侧、背面。青色表示参考多出的面积，橙色表示模型多出的面积。浅色道具、地面投影与暗部会影响边界判断。拖动滑块可复核原色。正面看脸宽与肩线，侧面看后脑、下颌和肘部，背面看发尾、后颈和衣领。发束走势、握笔角度和桌椅位置仍有差异。

M7.6 角色有 381,652 个三角形，含桌椅和道具共 708,084 个，地面阴影另计。M7.6 和 M7.7 保留高精度模型，M7.8 再验证减面、遮挡裁剪与多人预算。

## 运行

Windows 见[换机接续](../README.md#windows-x64)。macOS 安装 Godot 4.5.1 Standard 后，在仓库根目录执行。首次生成需要 Python 3、NumPy 和 Embreex，实测环境为 macOS arm64、Python 3.9、NumPy 2.0.2、Embreex 4.4.0.post1。已生成 dense.bin 的工作区可直接运行最后一行。左右拖动旋转，空格暂停或继续，Esc 退出。

```sh
cd apps/desktop
python3 -m venv .venv
.venv/bin/python -m pip install --only-binary=:all: -r requirements.txt
.venv/bin/python run.py --check
.venv/bin/python run.py
```

[启动脚本](../../../apps/desktop/run.py)优先使用环境变量 `GODOT`，也会查找 PATH、/Applications/Godot.app 和仓库 .tools 下的 Godot.app。默认进入透视实时版。以下命令可从 apps/desktop 目录直接传递 Godot 参数。

```sh
export GODOT=/Applications/Godot.app/Contents/MacOS/Godot
"$GODOT" --path . --rendering-method mobile --rendering-driver metal --resolution 680x900 --audio-driver Dummy -s study.gd
```

在最后一条命令末尾加 `-- --save "$PWD/generated/view.png" --angle -35` 可导出斜侧面。改为 `-- --save "$PWD/generated/view.png" --clear` 可导出透明图，配合修改 `--resolution` 检查小尺寸。

使用 `-- --sheet "$PWD/generated/views.png"` 和 `--resolution 668x888` 输出三视图。附加 `--silhouette` 生成纯色剪影。`-- --check` 检查完整写字周期。使用 `GODOT="$GODOT" ./tools/preview/preview.sh` 重建全部预览，需要 img2webp。

## 技术边界

[建模脚本](../../../apps/desktop/tools/model/build.py)在完整曲面计算遮蔽，[导出脚本](../../../apps/desktop/tools/model/export.py)把物体空间法线和遮蔽存入共享的 1024 × 1024 RGBA8 数据纹理。默认只生成 dense.bin。

[上衣网格](../../../apps/desktop/tools/model/shirt.py)用 Surface Nets 提取衣身与两条袖子的连续表面。翻领和袖口保留独立几何。上衣每个顶点对应图集里的一个纹素，顶点着色器先读取法线与遮蔽值，再由光栅化插值。

环境光遮蔽由 Embree 离线烘焙，运行时按遮蔽强度调整明暗。书页、桌面、脸部等静态接收面烘焙时排除执笔手、袖口与笔。纸上用跟随笔尖的近似接触阴影，随提笔高度衰减。地面按桌椅和鞋底位置叠加软阴影。其余遮蔽按写字初始姿势估算。

[Godot 脚本](../../../apps/desktop/study.gd)将张开的手掌作为握笔手的形态键，使用第二套 UV 采样对应法线。头发随头转动，眼睛独立眨动。书写时执笔手和笔共享变换。[着色器](../../../apps/desktop/render/clay.gdshader)固定袖子肩端，逐渐过渡到前臂的运动。当前没有完整骨架，初始姿势烘焙的遮蔽还需在托腮等大幅动作下复核。

在 M4 Pro 上检查 144 个时刻，前 116 帧笔尖与三角化书页的最大竖直误差按 180 像素视口换算约 0.028 像素。此项只验证笔尖接触。多人性能和换装仍需验证。

## 肩线复核

在上一轮 1774 × 887 正交三视图中，以正面 x=334 和背面 x=1449 为中心，分别向右和向左取 95 至 140 像素区间，每隔 5 像素检查肩部外沿。按红蓝通道差大于 42 估算前景，当前与参考的纵向差值正面最多 1 像素，背面最多 5 像素。这个区间避开笔和头部，不包括肘部及袖口。

检查运动时，使用 408 × 540 视口和 `-- --silhouette --hide-pencil --frames "$PWD/frames"`，先创建 frames 目录。剪影着色保留袖子顶点变形。取 x=122 至 146、y=225 至 290 的范围，逐列查找首个亮度低于 128 的像素。当前 144 帧中这 25 列的上沿保持稳定。

## 长焦透视和实时遮蔽实验

[同机位对比](../art/index.html#ao) · [透视三视图](renders/perspective.png) · [写字循环](renders/realtime.webp)

运行命令后加 `-- --perspective --ssao` 即可拖动旋转。透视机位按下表校准。去掉 `--perspective` 可单独检查正交投影。使用 `--no-ao` 关闭遮蔽。省略两个 AO 参数时沿用烘焙版。地面软阴影在三种模式下均保留。使用 `GODOT="$GODOT" ./tools/preview/preview.sh --realtime` 重新生成比较图和动画。

[实时着色器](../../../apps/desktop/render/ssao.gdshader)在 Mobile / Metal 上读取当前视口深度，按投影还原距离和相邻像素的深度斜率，沿 12 个方向分别采样 7 次。它只需要当前帧可见的表面，无法恢复画面外或被挡住的几何。实时版忽略烘焙遮蔽和旧版纸面接触阴影，仍使用原模型的法线。原模型构建流程仍生成烘焙数据以便比较。

本机 Mobile 的 3D MSAA 开启时，深度采样未得到有效结果。实时与关闭遮蔽的对照均改用两倍宽高渲染后缩小，烘焙版保持 MSAA。大视口的采样量和显存开销需要单独评估。Godot 4.5 [内置 SSAO](https://docs.godotengine.org/en/4.5/classes/class_environment.html#class-environment-property-ssao-enabled) 仅支持 Forward+。

第八轮在相机距离为 48 时测试。在启动参数中加入 `--bench-ao` 测帧间隔，移除过早退出参数。M4 Pro、136 × 180、单人、长焦透视、每次预热 48 帧后记录 288 帧，三次运行各自的中位数介于 8.19 至 8.30 毫秒，最慢的一组 P95 为 9.54 毫秒以内。Metal 视口 GPU 计时返回零，测量的是连续两次渲染结束之间的时间。数据接近 120 Hz 的刷新间隔，无法推断额外 GPU 时间、功耗或多人表现。

## 第九轮透视校准

机位参数由参考图估算。三个角度使用相同模型和写字定姿，分别渲染后按原始像素排列。相机旋转预览在三个校准点之间平滑过渡。

| 视角 | 方位角 | 俯角 | 相机距离 | 目标处纵向跨度 | 参考与实机头顶 y | 参考与实机落地 y |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| 正面 | 0° | 11.25° | 92 | 8.971 | 44 / 44 | 814 / 815 |
| 侧面 | 90° | 5° | 82 | 8.741 | 41 / 41 | 816 / 816 |
| 背面 | 180° | 2.05° | 42 | 8.668 | 41 / 41 | 816 / 816 |

坐标从画布左上角起算。头顶按前景颜色估计，落地点取桌椅腿最下缘，排除软阴影。数值只描述上下边界。正面书本与手掌、侧面眼睛和笔、背面椅背等位置仍有重影。
