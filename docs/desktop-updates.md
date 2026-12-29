# M9 桌面自动更新

目标是让用户继续看教室，在方便时点一次「重启更新」。M9.0–M9.4 的实现使用 [Velopack 1.2.161](https://github.com/velopack/velopack/releases/tag/1.2.161) 构建和安装，下载源是本仓库的公开 GitHub Releases。未配置正式更新公钥时，发行包可以检查更新并跳到对应版本的下载页，不能自动下载安装。已发布的旧版没有更新器，需要手动升级一次。

![模拟更新已就绪的设置窗口](screenshots/classroom/settings-app.png)

## 用户行为

- 打包版正常启动后至少等 30 秒再检查。成功后按 24 小时间隔检查，时间跨重启保存。失败后本次运行等一小时再试。源码、演示、审计与离线回放不发起后台网络请求。
- 在「应用设置」中分别切换自动检查和自动下载，或手动检查。Beta 默认包括正式版和预发布版，Stable 只选正式版。按数字比较三段版本号，跳过草稿和非标准标签。切换频道不会降级。
- 发现更新时齿轮显示绿点。下载时显示百分比。下载完毕后用户点击「重启更新」才安装。暂时退出会保留已下载的包，下次启动离线复核后继续提示。下载中断后下次重新下载。
- 更新只访问 GitHub API、发布附件及其下载重定向。GitHub 可见常规网络请求信息。请求不含用户项目、会话、目录、来源配置或设备 ID。安装期间退出教室，不触碰编排器进程。

## 实现与边界

| 阶段 | 代码和交付物 |
| --- | --- |
| M9.0 打包 | [package-updates.py](../scripts/package-updates.py) 包装已通过桌面检查的应用，构建与检查各平台安装产物 |
| M9.1 升级 | [macOS 隔离升级测试](../scripts/test-update-macos.cjs) 使用两份本地副本，临时 Ed25519 签名，实际执行增量合成、替换、重启检查 |
| M9.2 启动与退出 | [Godot 更新管理器](../apps/desktop/classroom/updates.gd) 管理后台请求，收到安装器已启动的响应才退出。Windows 启动器提前处理 Velopack 生命周期参数 |
| M9.3 CI/CD | [工作流](../.github/workflows/desktop.yml) 按平台构建，独立的 [发布步骤](../scripts/update-release.cjs) 在标签任务中签名，公开前重新验签与校验附件 |
| M9.4 设置 | 自动检查、后台下载、进度、频道、绿点、手动更新、更新说明、重启安装，中英文界面和偏好持久化 |

[更新进程](../apps/desktop/updates/client.cjs) 当前直接复用随包 Node.js，仅依赖内置模块。Godot 通过标准输入发送一行 JSON，字段包括 operation、channel、current、expected、cache、pid。进程输出一行或多行 JSON，包含 state、version 和可选 percent。操作有 check、download、resume、apply。不复用会话 RPC，不开启本地服务。替换为原生实现时只需替换工作进程和启动参数，保持清单、命令和状态协议即可。构建时的 Node 脚本独立运行。

Velopack 负责生成更新包、合成增量和安装。应用调用随包的 Update.exe、UpdateMac、UpdateNix，使用 patch 和 apply 子命令，传入具体的包路径、根目录、缓存目录和等待退出的 Godot PID。升级 vpk 版本时需重新验证这组参数、文件路径与退出顺序。

| 平台 | 支持应用内安装的版本 | 兼容路径 |
| --- | --- | --- |
| macOS arm64 | DMG 中的 Velopack .app，复制至可写目录后运行 | 从挂载卷或 App Translocation 运行时跳转下载页 |
| Windows x64 | 带 Update.exe、current 和 .portable 的 Portable.zip | 原 ZIP 仍提供手动下载 |
| Ubuntu x64 | AppImage，要求文件及父目录可写，支持挂载并提供 APPIMAGE、APPDIR | TAR.GZ 保留 GNOME 安装脚本等原有路径 |

设置仍在 user://orca-appearance.cfg 的 classroom 段，键为 update_check、update_download、update_channel、update_last、update_notice 和 update_pending。包与已签清单在 user://updates 中。包名由固定平台和版本生成，不执行清单指定的命令或任意下载地址。可用增量需要本地保留匹配的上版全量包，首次安装一般走全量。临时目录与正式文件分开，未通过校验的文件不会成为待安装版本。再次下载会清理超过一天的残余临时目录。

## 发行与密钥

普通构建不接触私钥。从 v0.8.0 起，仓库跟踪正式公钥，签名私钥由 GitHub Actions Secret 提供。未启用时 CI 仍会构建更新产物，CD 仅公开原有三个平台及校验文件。

1. 正式启用前，在可信环境生成专用 Ed25519 密钥，将 SPKI PEM 公钥放到 apps/desktop/updates/public.pem。私钥使用 PKCS#8 PEM，离线备份，在受保护的发布流程中配置 Actions Secret `UPDATE_SIGNING_KEY`。不要把私钥放进工作区或测试产物。密钥轮换须先考虑存量客户端的信任迁移。
2. 标签任务仅从已公开且签名通过的上一次发布获取增量基包。无基包时发布全量。打包机用目标平台的原生更新程序重建一次增量结果，逐文件核对内容和权限。压缩后的字节可能因工具不同而变化，故将已核对的重建包作为规范全量包，签署其最终 SHA-256 和大小。客户端重建失败自动回退至该全量包。
3. 单平台的 update-平台.json 包含 base64 编码的原始清单和签名。签名覆盖应用、平台、版本、频道、包大小及摘要、可选基版和增量摘要。CI 创建 Beta 草稿时签名，公私钥不匹配或缺少私钥会阻止创建。手动公开时复用草稿并验签，无需重签。客户端只查询已公开版本。当前 CD 仅创建 Beta，Stable 选择逻辑已预留。
4. 更新签名独立于操作系统的开发者签名或公证。macOS 仍使用 ad hoc 签名。实际发布前还需要 M9.5 的三平台安装、权限、断电恢复、首次安装与正式签名验证。未承诺安装后健康检查失败能自动回滚。商店版应沿用商店更新渠道。

## 本地验证

安装 .NET SDK 后运行 `dotnet tool install --global vpk --version 1.2.161` 并将工具加入 PATH。Ubuntu 构建额外安装 squashfs-tools 和 librsvg2-bin。最终用户无需 .NET。先按[发行文档](releasing.md)构建普通应用，再执行下列命令。

```sh
node --test apps/desktop/tests/updates.test.cjs
python3 scripts/package-updates.py
# macOS only, takes the unwrapped .app as input
node scripts/test-update-macos.cjs "dist/AI First Pri.app"
DMG_SOURCE=dist/update-app bash scripts/package-3d-dmg.sh
```

本地验证使用模拟的发布列表和本地文件流，实际运行原生安装程序，重启参数为 --check。macOS arm64 已验证 0.7.0 至本地测试版 0.7.1，未创建 GitHub 标签。Windows 已交叉打包核对结构。v0.8.0 三个平台均已通过 Actions 构建。标签任务使用只读权限查询历史版本，只有签名、摘要验证通过的旧包才能生成增量。若无法获取基包或增量无法复原，发布原始全量包。Windows、Ubuntu 尚需原生安装与升级验收。
