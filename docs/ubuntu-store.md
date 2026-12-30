# AI First Pri · Ubuntu App Center

Snap Store 已注册 `ai-first-pri`，面向 Ubuntu Desktop x86-64。当前为 Classic 候选包。
[账户后台](https://snapcraft.io/account/snaps)的名称预留、Classic 审批、上传 revision 和向公开频道发布是四个独立步骤。

## 安装体验

公开发布到 latest/stable 后，在支持的桌面上搜索 AI First Pri 或 ai-first-pri。
[App Center](https://ubuntu.com/desktop/docs/en/latest/explanation/snap-and-deb-packages/) 默认搜索 Snap，
[安装时根据频道传递 classic 标志](https://github.com/ubuntu/app-center/blob/2b5dab45a6d322bf843f4df64c74c0c7abab7c56/packages/app_center/lib/snapd/snap_model.dart#L115-L121)。
图形安装可能需要系统授权。命令行等效为 `sudo snap install ai-first-pri --classic`。
Classic 使用当前用户权限访问宿主环境，目标为 Ubuntu Desktop，排除 Ubuntu Core。

- 需要 Vulkan 驱动。可用 `ai-first-pri --demo` 查看虚构会话。真实模式依赖用户已安装的客户端及其本机接口。
- GNOME Wayland 的贴边、跨工作区置顶和窗口激活增强需要用户主动运行 `ai-first-pri.gnome-extension`。
  按提示重新登录并启用。卸载前运行 `ai-first-pri.gnome-extension --uninstall` 可删除用户目录里的扩展。
  X11 无需此扩展，窗口切换可能需 xdotool 或 wmctrl。
- AI First Pri 在本机处理会话和偏好，发布者不收集个人信息、遥测或会话内容。
  用户主动提交的回复交给所选客户端，客户端可能连接第三方服务并产生费用。Snap 更新由 snapd 管理。

## 构建与发布边界

在 Ubuntu 24.04 amd64 上按照 [独立工作流](../.github/workflows/ubuntu-store.yml) 准备环境，
运行 `python scripts/package-3d-linux.py --rebuild --snap`。脚本先完成便携包验证，再以
[清单](../apps/desktop/linux/snap/snap.yaml) 生成 meta/snap.yaml，用 snap pack 构建。
Snap 使用同一 Godot、Node.js、模型和许可文件，移除应用内更新器，保留 GitHub 便携包原有行为。

[测试记录](https://github.com/sanitor/ai_1st_pri/actions/runs/52662193678)包含 SHA-256 校验、
本地安装、实际桌面文件及图标检查、已安装启动器的无头姿势测试和
[Strict/Classic 对照](../scripts/test-snap-confinement.sh)。后者只在一次性 runner 上创建模拟 CLI。
不将本地未签名测试包作为用户下载渠道。公开前仍需实测 GNOME X11、Wayland、Vulkan、真实客户端切换与回复。

1. 按 [官方模板](https://forum.snapcraft.io/t/about-the-classic-confinement-category/43830) 在 Classic 分区申请，等待技术审核和发布者核验。
2. 首次上传可在登录的 Ubuntu 开发机运行 `snapcraft upload dist/ai-first-pri_0.8.1_amd64.snap`。
   不带 release 参数，单独核对商店审查结果。网页登录不会让 CI 获得上传权限。
3. 合入主线后可选手动触发 Ubuntu Store candidate，勾选 upload 才会上传。
   在 GitHub 的 snap-store environment 配置仅限本包、限时、无发布权限的 SNAPCRAFT_STORE_CREDENTIALS，
   建议限制 main 并要求批准。不要将凭据写入仓库或日志。
4. 检查商店图标、隐私说明、支持链接、开发工具分类和无真实数据的截图。审核通过后先验证 beta，
   验收通过再将同一 revision 推向 latest/stable。确认 App Center 里可搜索、点击安装、启动和更新。
