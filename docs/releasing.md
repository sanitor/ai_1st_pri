# AI First Pri · Windows 发布

版本号由仓库根目录的 [VERSION](../VERSION) 提供，格式为 `MAJOR.MINOR.PATCH`。修改版本时同步更新中英文 README 的下载链接和 `docs/releases/v<版本>.md`。保留旧版源码和历史发行包。

## 本地构建

按[开发说明](../apps/desktop/README.md#从源码运行)准备 Windows x64 环境。在仓库根目录运行以下 PowerShell 命令。

```powershell
$version = (Get-Content VERSION -Raw).Trim()
python scripts/package-3d.py --rebuild --tag "v$version"
if ($LASTEXITCODE) { throw "Build failed" }
Get-FileHash "dist/AI-First-Pri-v$version-Windows-x64.zip"
```

打包脚本校验版本、模型、动画和插件，解压后运行 `AI First Pri.exe --check`。本机完整回归另在 `apps/desktop` 下运行 `python verify_classroom.py`。

## GitHub Actions

推送匹配 VERSION 的版本标签会构建 Windows x64 ZIP 和 SHA-256 文件，并创建 Alpha 草稿。检查草稿后，在该标签上手动运行 Desktop CI and release，勾选 `publish_alpha` 以发布。发布脚本检查标签提交、文件名、压缩包内版本和上传后的两个文件摘要，拒绝覆盖已发布版本和其他来源的草稿。
