# AI First Pri · Microsoft Store 上架

商店 ID 为 `9NLFLGS75JQQ`，包系列名为 `ShinyTeng.AIFirstPri_96403ysm5gz52`。正式身份和商店版本由 [AppxManifest.xml](../apps/desktop/windows/store/AppxManifest.xml) 管理。首次候选版本为 1.0.0.0。每次提交新包递增前三段之一，第四段保留 0。GitHub Beta 仍使用仓库根目录 VERSION。

## 生成候选包

[Windows Store candidate](../.github/workflows/windows-store.yml) 在 windows-store 分支推送时运行，合入默认分支后可手动触发。工作流只构建，未连接 Partner Center。下载 microsoft-store-x64 工作流产物，解压后比对 SHA-256，只上传其中的 MSIX。

Windows x64 本地复现需要 Python 3.11、Node.js 24、Windows SDK、.NET Framework 编译器及仓库桌面构建工具。在仓库根目录运行以下命令。

```powershell
python -m pip install --only-binary=:all: -r apps/desktop/requirements.txt
npm ci --ignore-scripts --prefix apps/desktop
python scripts/package-3d.py --store --rebuild
Get-FileHash dist/*.msix
```

打包流程运行桌面测试，重建模型，移除 GitHub 更新客户端，生成商店图标，用 MakeAppx 打包和解包，逐文件核对并运行启动器 --check。检查通过只证明解包后的文件可运行。商店负责签名和分发更新。不要公开分发未签名的候选包。

## 提审前

1. 在 Partner Center 选择已预留的 AI First Pri，创建提交。设置免费、生产力、手动发布，核对市场与年龄分级。上传 MSIX，核对包身份、架构和语言检测结果。
2. 用测试签名副本或受控测试分发在干净的 Windows x64 设备上验证安装、开始菜单启动、无来源引导、连接真实客户端、贴边和多屏、打开会话、退出重启、卸载。验证商店目录只读、设置持久化、已有 Beta 更新提醒不出现。测试键盘和屏幕阅读器，运行 Windows App Certification Kit。留存测试结果。
3. 发布并核验[隐私说明](windows-store-privacy.md)的稳定公开链接。中英文商店页使用真实 Windows 截图，仅展示虚构项目和对话，不含真实桌面、路径或账户。核对硬件和第三方客户端要求。商店链接仅在上线后用于宣传。
4. 提交受限能力说明和审核步骤，审核通过后手动发布。后续升级仍通过 Partner Center 提交。

## 商店文案草稿

**简体中文**

让 AI 忙，你去过自己的生活。

AI 一小把项目里的 AI 助手变成桌面右侧的一排小朋友。工作时埋头写字，完成时亮起灯泡。你可以继续读文章、逛商店或联系朋友，需要你时再回来。悬停查看进度，展开项目切换成员，给每个项目选校服，给每位成员换发型和配饰。

实时状态需要另行安装并配置兼容的本地客户端。默认支持 Orca，另提供实验性的 ThinkRail、T3 Code 和本地 Codex 来源。一次连接一种来源。需要支持 Vulkan 的显卡和驱动。应用免费，第三方服务可能收费。

**English**

Let your agents work while you get on with your day.

AI First Pri turns your AI agents into a tiny classroom along the right edge of your desktop. Students write while they work and light up when a result is ready. Hover for status, expand a project to switch members, and choose outfits, hairstyles and accessories.

Live status requires a separately configured local client. Orca is the default. ThinkRail, T3 Code and local Codex support are experimental. Connect one source at a time. A Vulkan-capable GPU and driver are required. The app is free. Third-party services may charge for use.

## Certification notes

AI First Pri is a Windows x64 desktop utility. It requires runFullTrust to launch the bundled Godot renderer and Node.js session bridge, locate supported local desktop clients, read session status, position a transparent desktop overlay, and bring the selected conversation to the foreground. Optional bubble actions can send replies to the selected client. The app runs as the current user. Microsoft Store handles updates.

Launch AI First Pri from Start. Look for the classroom controls on the right edge of the primary display. Open Settings and select Source. With no supported client, check the installation guidance. For live testing, start Orca with its CLI enabled and a test project, then select Orca. Hover over a student, expand the project and switch members. Hover excerpts and supported bubble actions are on by default. Use non-sensitive test conversations. You can turn both off in App Settings. Sending messages can incur third-party usage costs. Use the close control next to Settings to quit.

参考 [MSIX 上架检查清单](https://learn.microsoft.com/en-us/windows/apps/publish/store-readiness-checklist) 和 [MSIX 手动打包](https://learn.microsoft.com/en-us/windows/msix/desktop/desktop-to-uwp-manual-conversion)。
