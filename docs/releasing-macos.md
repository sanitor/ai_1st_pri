# 3D 与 Legacy 统一发布

[Desktop CI and release](../.github/workflows/desktop.yml) 使用 GitHub 托管的 Windows 和 macOS 运行器。三个包共用 `apps/legacy/pubspec.yaml` 的版本、同一提交和 `vX.Y.Z` 标签。PR、main 推送和分支上的手动运行只构建测试。不要再创建 `windows-v*` 标签。

## 构建矩阵

| 版本 | 平台 | 发布文件 |
| --- | --- | --- |
| 3D | Windows x64 | `AI-1st-Pri-3D-vX.Y.Z-Windows-x64.zip` |
| Legacy 2D | Windows x64 | `AI-1st-Pri-Legacy-vX.Y.Z-Windows-x64.zip` |
| Legacy 2D | macOS arm64 + x86_64 | `AI-1st-Pri-Legacy-vX.Y.Z-macOS-universal.dmg` |

3D 在 Windows 上从源码生成模型并简化到两档。CI 使用 Godot 4.5.1 无界面模式验证动作和 LOD，再把 ZIP 解压到带空格和中文的路径，测试发布运行时、启动器与内置 Node 模块。测试不连接真实 Orca。图形界面、透明命中和真实显卡表现需在 Windows 桌面验证，使用[完整离线回归](../apps/desktop/README.md#从源码运行)。

### 本地制作 3D 包

在 Windows x64 上安装 Python 3.11 和 Node.js，从仓库根目录运行。使用系统 .NET Framework 4.x 的 C# 编译器生成 GUI 启动器。脚本从官方发行包获取 Godot 与 Node.js，按固定 SHA-256 校验，缓存到 `.tools/desktop-build`。无需安装 Godot 编辑器。

```powershell
py -3.11 -m venv apps/desktop/.venv
$python = "apps/desktop/.venv/Scripts/python.exe"
& $python -m pip install --only-binary=:all: -r apps/desktop/requirements.txt
npm ci --prefix apps/desktop --ignore-scripts
node --test apps/desktop/tests/orca_bridge.test.cjs experiments/orca_live/test.cjs
& $python scripts/package-3d.py --rebuild
```

产物在 `dist/`。传入 `--tag vX.Y.Z` 可像标签工作流一样核对版本。历史版本的下载文件名不变。

### 本地制作 Legacy Windows 包

使用 Flutter 3.44.8 和 Visual Studio 桌面 C++ 工具链。在 `apps/legacy` 下运行 `flutter pub get --enforce-lockfile`，回到仓库根目录运行 `.\scripts\package-windows.ps1`。若使用独立 CMake 已经为当前源码构建了 Release x64，可加 `-UseExistingBuild` 仅执行版本检查、打包、解压和启动验证。CI 始终从源码构建。

## 准备版本

1. 更新 `apps/legacy/pubspec.yaml` 的版本和构建号，撰写 `docs/releases/vX.Y.Z.md`。签名说明由发布任务添加。
2. 推送 main，确认三个任务的测试和打包均通过。Windows 会完整解压后启动程序，macOS 会运行原生测试、检查通用架构、挂载 DMG 并校验签名。
3. 选择下列一种发布方式。需要 Apple Development 签名时，必须在推送标签前准备签名草稿。

## 全云端 Alpha

无需自备 Mac。先在目标提交创建统一标签。

```sh
git tag -a v0.4.0 -m "AI 一小 v0.4.0 Alpha"
git push origin refs/tags/v0.4.0
```

GitHub Actions 在三个构建任务成功后创建一份预发布草稿，包含两个 Windows x64 ZIP、一个 Legacy macOS 通用 DMG 和三个对应的 SHA-256 文件。Windows 未签名。macOS 使用 ad hoc 签名，仅验证包的完整性，不提供 Apple 开发者身份认证，也没有公证，系统可能阻止启动。

确认接受该签名方式后，在 Actions 选择 Desktop CI and release → Run workflow，选择同一个版本标签，勾选 `publish_ad_hoc_alpha`。也可以执行以下命令。

```sh
gh workflow run desktop.yml --ref v0.4.0 -f publish_ad_hoc_alpha=true
```

该操作重新构建三个包，并使用本次运行的产物更新草稿。校验通过后一次性公开为 Pre-release。分支上的手动运行即使勾选也不会发布。

## Apple Development 签名 Alpha

延续 v0.1.0 的签名方式。签名 Mac 需要 Xcode、Flutter 3.44.3、gh 和钥匙串中的开发者私钥。使用 `security find-identity -v -p codesigning` 确认证书。仓库变量 `MACOS_SIGNING_CERT_SHA1` 只保存公开指纹。

在干净且已推送的 main 上运行以下命令，示例版本号需替换为尚未创建的标签。

```sh
tag=v0.4.0
scripts/stage-macos.sh "$tag"
git tag -a "$tag" -m "AI 一小 $tag Alpha"
git push origin "refs/tags/$tag"
```

CI 会下载草稿中的 DMG 及校验文件，检查版本、架构、应用、内嵌框架和 DMG 的证书指纹，追加两个 Windows 包与校验文件，再发布。开发者签名校验失败时流程停止，不会切换到 ad hoc 签名。

## 验收与重试

发布任务检查草稿目标提交、六个附件的名称和 GitHub SHA-256 摘要。已公开的 Release 不会被覆盖。网络故障可重跑失败任务。如果代码需要改动，使用新版本，不移动公开标签。

发布后检查三个包的下载和安装，更新中英文 README 的版本、签名说明和下载入口。保留历史下载链接。长期稳定性验证见 [常驻采样与恢复检查](technical-design.md#复测方法)。
