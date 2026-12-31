# 3D 模型和预览工具

在 [apps/desktop](../README.md) 完成依赖安装，并在该目录执行以下命令。普通开发直接运行 `python run.py --blue --projects --orca`，启动器会按需生成模型。

## 模型

| 命令 | 输入和产物 |
| --- | --- |
| `python run.py --rebuild --lod auto --check` | 强制重建并验证动作、换装和 LOD 切换 |
| `python tools/model/build.py 128` | [曲面与骨骼参考点](model/build.py)、[上衣网格](model/shirt.py)和[导出器](model/export.py)生成 `generated/models/dense.bin` |
| `node tools/model/lod.mjs` | 读取高精度模型，用 meshoptimizer 生成 50000、15000、5000 三档。发布包只复制后两档 |

`generated/` 是可重建的本地输出目录。修改模型文件名或格式时，同步核对 [Godot 读取端](../study.gd)、[启动器](../run.py)和[打包清单](../../../scripts/desktop_runtime.py)。

## 图像与动画

动画编码需要 `img2webp`。以下命令默认将结果写到 `generated/previews/`，不会改动已入库的 [M7 对照页](../../../experiments/godot_m7/art/index.html)。

| 命令 | 输出 |
| --- | --- |
| `python run.py --export-wardrobe` | 两套服装的动作、关键帧、蓝衣转台和三视图 |
| `python run.py --export-waiting` | 托腮三视图、正侧面动作及桌面尺寸动画。另有 `--export-done`、`--export-idle`、`--export-error` |
| `bash tools/preview/preview.sh --realtime` | macOS 透视与遮蔽对照。需要高精度模型及 PATH 中的 Godot，或设置 GODOT 指向可执行文件。去掉参数可生成正交预览 |
| `python -m tools.preview.lod_preview` | 四档模型的不同尺寸对照，保存在 `lod/` 子目录。先生成全部三档 LOD |

更新说明文档时，先检查输出，再按需替换 [状态动画](../../../docs/screenshots/states/) 或 [教室截图](../../../docs/screenshots/classroom/)。例外是 Windows 的 `python -m tools.preview.record_readme`，该命令直接更新仓库首页的演示动画。只使用虚构会话，避免截取实际桌面。

## 性能验证

- `python -m tools.bench.lod_bench` 单独测量 1、10、20 人场景，输出在 `generated/previews/lod/`。与预览导出分开执行，避免 GPU 负载干扰。
- Windows 通过 `python -m tools.bench.audit_windows` 测试窗口行为，使用 `python -m tools.bench.overlay_bench --async-hit` 测量透明窗口开销。
- [历史诊断与对照](../../../experiments/godot_m7/desktop/README.md)保留采样环境、命令和原始记录。Windows 原生分层窗口实验可用 `python -m windows.build_layered` 单独构建，不随应用发布。

### macOS 主进程内存

在 apps/desktop 运行 `python3 tools/bench/memory_macos.py "../../dist/AI First Pri.app" --seconds 60 > /tmp/pri-memory.csv`。工具仅启动指定包的离线演示并在结束时关闭该实例。使用同一屏幕和缩放，保持鼠标远离测试窗口。记录 Darwin 的 physical footprint 和 resident size，前者包含压缩页，后者不能反映全部占用。两列不相加。使用 `--seconds 3600` 延长到一小时。

2026-12-31，M4 Pro、macOS 26.5.1、2× 屏幕、9 个虚构项目 14 位成员，启动后每秒采样一次。旧版 5834508 和本地 852004d 各测 60 秒。最后 30 秒 footprint 中位数分别为 693.33、545.61 MiB。主要改动是共用苹方 TTC。这个场景没有来源子进程，不能推断真实会话、长时扩展和气泡打开后的峰值。
