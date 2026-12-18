# M7.5 绿衣同学 · 哑光手办

第十四轮的实时三视图和写字动画已在 Windows / Vulkan 上重建。[原尺寸透明动画](desktop.webp)为 136 × 180，[放大版](realtime.webp)为 408 × 540。见[本轮实测与复现步骤](../README.md)。

[三视图叠加比较](../art/index.html) · [透视实时三视图](perspective.png) · [正交烘焙三视图](views.png) · [正面](front.png)和[斜侧面](angle.png)来自 Godot 4.5.1 Mobile / Metal 的独立 3D 视口。另有高 [120](tiny.png) 和 [180](small.png) 像素的透明视口。设计参考为[方案 B](../art/styles.png)和[三视图](../art/turnaround.png)，两张参考图均为生成的概念图。引擎无需读取任何参考图或截图。

## 造型确认

[写字循环](realtime.webp)长 4.8 秒，共 144 帧。三视图、旋转和动画都使用同一个高精度模型。对照页默认叠加实时透视图与参考图，可切换左右分割或[引擎剪影](perspective-mask.png)差异，分别放大正、侧、背面。青色表示参考多出的面积，橙色表示模型多出的面积。浅色道具、地面投影与暗部会影响边界判断。拖动滑块可复核原色。正面看脸宽与肩线，侧面看后脑、下颌和肘部，背面看发尾、后颈和衣领。发束走势、握笔角度和桌椅位置仍有差异。

第十四轮角色有 382,460 个三角形，含桌椅和道具共 708,892 个，地面阴影另计。M7.6 和 M7.7 保留高精度模型，M7.8 再验证减面、遮挡裁剪与多人预算。

## 运行

Windows 见[换机接续](../README.md#windows-x64)。macOS 安装 Godot 4.5.1 Standard 后，在仓库根目录执行。首次生成需要 Python 3、NumPy 和 Embreex，实测环境为 macOS arm64、Python 3.9、NumPy 2.0.2、Embreex 4.4.0.post1。已生成 dense.bin 的工作区可直接运行最后一行。左右拖动旋转，空格暂停或继续，Esc 退出。

```sh
cd experiments/godot_m7/figure
python3 -m venv .venv
.venv/bin/python -m pip install --only-binary=:all: -r requirements.txt
.venv/bin/python run.py --check
.venv/bin/python run.py
```

[启动脚本](run.py)优先使用环境变量 `GODOT`，也会查找 PATH、/Applications/Godot.app 和仓库 .tools 下的 Godot.app。默认进入透视实时版。以下命令可从 figure 目录直接传递 Godot 参数。

```sh
export GODOT=/Applications/Godot.app/Contents/MacOS/Godot
"$GODOT" --path . --rendering-method mobile --rendering-driver metal --resolution 680x900 --audio-driver Dummy -s study.gd
```

在最后一条命令末尾加 `-- --save "$PWD/view.png" --angle -35` 可导出斜侧面。改为 `-- --save "$PWD/view.png" --clear` 可导出透明图，配合修改 `--resolution` 检查小尺寸。

使用 `-- --sheet "$PWD/views.png"` 和 `--resolution 668x888` 输出三视图。附加 `--silhouette` 生成纯色剪影。`-- --check` 检查完整写字周期。使用 `GODOT="$GODOT" ./preview.sh` 重建全部预览，需要 img2webp。

## 技术边界

[建模脚本](build.py)在完整曲面计算遮蔽，[导出脚本](export.py)把物体空间法线和遮蔽存入共享的 1024 × 1024 RGBA8 数据纹理。默认只生成 dense.bin。

[上衣网格](shirt.py)用 Surface Nets 提取衣身与两条袖子的连续表面。翻领和袖口保留独立几何。上衣每个顶点对应图集里的一个纹素，顶点着色器先读取法线与遮蔽值，再由光栅化插值。

环境光遮蔽由 Embree 离线烘焙，运行时按遮蔽强度调整明暗。书页、桌面、脸部等静态接收面烘焙时排除执笔手、袖口与笔。纸上用跟随笔尖的近似接触阴影，随提笔高度衰减。地面按桌椅和鞋底位置叠加软阴影。其余遮蔽按写字初始姿势估算。

[Godot 脚本](study.gd)控制九个网格组。头发随头转动，眼睛独立眨动。执笔手和笔共享变换。[着色器](clay.gdshader)固定袖子肩端，逐渐过渡到前臂的运动。当前没有完整骨架，初始姿势烘焙的遮蔽还需在托腮等大幅动作下复核。

在 M4 Pro 上检查 144 个时刻，前 116 帧笔尖与三角化书页的最大竖直误差按 180 像素视口换算约 0.028 像素。此项只验证笔尖接触。多人性能和换装仍需验证。

## 肩线复核

在上一轮 1774 × 887 正交三视图中，以正面 x=334 和背面 x=1449 为中心，分别向右和向左取 95 至 140 像素区间，每隔 5 像素检查肩部外沿。按红蓝通道差大于 42 估算前景，当前与参考的纵向差值正面最多 1 像素，背面最多 5 像素。这个区间避开笔和头部，不包括肘部及袖口。

检查运动时，使用 408 × 540 视口和 `-- --silhouette --hide-pencil --frames "$PWD/frames"`，先创建 frames 目录。剪影着色保留袖子顶点变形。取 x=122 至 146、y=225 至 290 的范围，逐列查找首个亮度低于 128 的像素。当前 144 帧中这 25 列的上沿保持稳定。

## 长焦透视和实时遮蔽实验

[同机位对比](../art/index.html#ao) · [透视三视图](perspective.png) · [写字循环](realtime.webp)

运行命令后加 `-- --perspective --ssao` 即可拖动旋转。透视机位按下表校准。去掉 `--perspective` 可单独检查正交投影。使用 `--no-ao` 关闭遮蔽。省略两个 AO 参数时沿用烘焙版。地面软阴影在三种模式下均保留。使用 `GODOT="$GODOT" ./preview.sh --realtime` 重新生成比较图和动画。

[实时着色器](ssao.gdshader)在 Mobile / Metal 上读取当前视口深度，按投影还原距离和相邻像素的深度斜率，沿 12 个方向分别采样 7 次。它只需要当前帧可见的表面，无法恢复画面外或被挡住的几何。实时版忽略烘焙遮蔽和旧版纸面接触阴影，仍使用原模型的法线。原模型构建流程仍生成烘焙数据以便比较。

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
