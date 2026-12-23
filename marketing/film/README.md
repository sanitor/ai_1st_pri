# 《省下来的时间，归你。》第三版制作记录

[分镜](../film-script.zh-CN.md) · 横版 1920 × 1080 · 竖版 1080 × 1920 · 24 fps · 60 秒

第三版用 `cut.html`、`cut.js`、`live.js` 和 `draw.js`。人物段使用 AI 生成的虚构办公室及女开发者的十二张写实电影静帧，通过剪辑和推拉镜头表现情绪。购物商城使用 16 张虚构商品图。工作区按 [Orca 公开界面](https://raw.githubusercontent.com/stablyai/orca/main/docs/assets/readme-hero.jpg)和[项目侧栏示例](https://raw.githubusercontent.com/stablyai/orca/main/docs/assets/readme-features/parallel-worktrees.poster.jpg)重绘，未使用标识或真实会话。桌面使用本机系统默认壁纸和图标，菜单、Dock、软件窗口与鼠标为模拟演示。竖屏对工作区改为上下分栏。小人和气泡由 Godot 演示场景渲染。录制不读取当前桌面。

## 本地复现

在 macOS 上准备项目使用的 Godot、模型、Node.js、Python 3 和 NumPy。另需 FFmpeg、img2webp、playwright-core 和 Chromium。下列命令从仓库根目录运行。设置 CHROME 指向本地 Chromium 可执行文件，确保 Node 能解析 playwright-core。

```sh
mkdir -p dist/film-v3
for mode in "" "--dress-film"; do
(cd apps/desktop && ../../.tools/Godot.app/Contents/MacOS/Godot \
  --rendering-method mobile --rendering-driver metal --audio-driver Dummy \
  --resolution 136x180 --quit-after 1700 -s tests/readme.gd -- --perspective \
  --lod auto --ssao --blue --overlay --async-hit --projects --classroom-demo --slow-film $mode)
done

swift marketing/film/mac-assets.swift
cp /System/Library/Wallpapers/.default/DefaultAerial.jpg dist/film-v2/mac.jpg
python3 marketing/film/cut-mix.py
node marketing/film/cut.cjs wide
node marketing/film/cut.cjs portrait
```

录制成功会打印 `PASS slow film`，生成 620 帧。第二次调用另录 12 套造型和设置界面。传入秒数可单独检查镜头，无需音轨，例如 `node marketing/film/cut.cjs portrait 20.31 20.84 22.5 30.5 45.5`。

配乐、门禁脚步、桌面拟音和单次铃声来自 Sound 生成的四条原创素材。没有录制角色人声。源音轨在本机 `dist/slow/sound/`，分别为 music-45s-*.wav、music-25s-*.wav、music-8s-*.wav、music-3s-*.wav，保留在发布包和 Git 之外。重新混音需要这四个文件。已有混音时可直接放在 `dist/film-v3/mix.wav` 跳过 cut-mix.py。

本机生成的系统素材放在 dist/film-v2 下，无需添加到源代码。导出的 wide、portrait MP4 分别对应发布包内的 16x9、9x16 文件。把两份 MP4 复制到 `dist/film-v3/export/`，分别命名为 `AI-First-Pri-16x9.mp4` 和 `AI-First-Pri-9x16.mp4`。运行 `bash marketing/film/excerpt.sh` 从发布包的横版提取双语 README 共用的无声片段。

播放器模板在 `marketing/film/player.html`。将以下命令接在渲染步骤后，可生成带封面的横竖版预览页。

```sh
out=dist/film-v3
mkdir -p "$out/export"
cp marketing/film/player.html "$out/export/index.html"
cp "$out/AI-First-Pri-wide.mp4" "$out/export/AI-First-Pri-16x9.mp4"
cp "$out/AI-First-Pri-portrait.mp4" "$out/export/AI-First-Pri-9x16.mp4"
for file in "$out"/export/AI-First-Pri-*.mp4; do
  ffmpeg -loglevel error -ss 16.55 -i "$file" -frames:v 1 -q:v 2 -y "${file%.mp4}-cover.jpg"
done
```
