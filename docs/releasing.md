# AI First Pri · Windows、macOS 与 Ubuntu Beta 发布

版本号由仓库根目录的 [VERSION](../VERSION) 提供，格式为 `MAJOR.MINOR.PATCH`。修改版本时同步更新中英文 README 的下载链接和 `docs/releases/v<版本>.md`。保留旧版源码和历史发行包。

Mac App Store 的发行渠道、资格评估和待办事项见[发行调研与 SPI 申请记录](mac-app-store.md)。

## 本地构建

按[开发说明](../apps/desktop/README.md#从源码运行)准备 Windows x64 环境。在仓库根目录运行以下 PowerShell 命令。

```powershell
$version = (Get-Content VERSION -Raw).Trim()
python scripts/package-3d.py --rebuild --tag "v$version"
if ($LASTEXITCODE) { throw "Build failed" }
Get-FileHash "dist/AI-First-Pri-v$version-Windows-x64.zip"
```

打包脚本校验版本、模型、动画和插件，解压后运行 `AI First Pri.exe --check`。本机完整回归另在 `apps/desktop` 下运行 `python verify_classroom.py`。

在 Apple Silicon 上按 [macOS 开发说明](../apps/desktop/README.md#macos)安装依赖。如果正在运行 dist 下的教室，请先退出该副本，再在仓库根目录构建 DMG。

```sh
apps/desktop/.venv/bin/python scripts/package-3d-macos.py
bash scripts/package-3d-dmg.sh "v$(cat VERSION)"
```

macOS 构建会核对 Godot 和 Node 运行时摘要，检查插件、动画和签名。DMG 挂载后再次核对架构、版本、签名，再将应用复制到临时目录，卸载镜像并运行模型检查。应用使用 ad hoc 签名，未做 Apple 公证。

在 Ubuntu / Linux x64 上按 [Ubuntu / Linux 开发说明](../apps/desktop/README.md#ubuntu--linux)准备好 Python 3.11 虚拟环境和 Node 依赖，从仓库根目录运行：

```sh
version="$(tr -d '\r\n' < VERSION)"
apps/desktop/.venv/bin/python scripts/package-3d-linux.py --rebuild --tag "v$version"
```

Linux 打包脚本按固定 SHA-256 下载并校验 Godot 4.5.1 Linux 导出模板与 Node.js 24 运行时，内置启动脚本、`.desktop` 安装脚本和 GNOME 46–50 桥接扩展，生成 `dist/AI-First-Pri-v<版本>-Linux-x64.tar.gz` 及 `.sha256`，解压到含空格和中文的临时目录后验证所有插件、无僵尸子进程及模型动画检查。

## 应用内更新

自动更新的准备、密钥和本地验证见 [M9 自动更新](desktop-updates.md)。普通包仍能单独构建。CI 会额外运行 `python scripts/package-updates.py`。macOS 通过 `DMG_SOURCE=dist/update-app` 把包装后的应用装入 DMG。Windows 和 Linux 保留原始便携包。

## GitHub Actions

主线推送和拉取请求会并行检查 Windows x64、macOS arm64 与 Ubuntu Linux x64。推送匹配 VERSION 的标签时，三端都通过后才创建 GitHub Beta 预发布草稿。基础产物为 Windows ZIP、macOS DMG、Linux TAR.GZ 和三份 SHA-256 文件。启用更新签名后增加独立的 Windows Portable ZIP、Linux AppImage、对应校验文件、各平台的签名清单和完整包，以及可用的增量包。

核对草稿后在对应标签运行 Desktop CI and release，启用 `publish_beta`。也可执行以下命令。

```sh
gh workflow run desktop.yml --ref "v$(cat VERSION)" -f publish_beta=true
```

发布时直接下载已验收的草稿文件，不重新构建。发布脚本核对标签提交、草稿归属和全部上传文件的摘要。已发布版本或其他来源的草稿不会被覆盖。发布后用 GitHub Release 页面核对下载链接。

双语宣传页在安装包公开后按[站点发布步骤](../marketing/site/README.md#发布到-github-pages)更新，确保入口对应已发布的版本。
