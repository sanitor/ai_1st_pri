# Windows 与 macOS 统一发布

[Desktop CI and release](../.github/workflows/desktop.yml) 使用 GitHub 托管的 Windows 和 macOS 运行器。两端共用 Flutter 工程的版本、提交和 `vX.Y.Z` 标签。PR、main 推送和分支上的手动运行只构建测试。不要再创建 `windows-v*` 标签。

## 准备版本

1. 更新 `experiments/flutter_overlay_spike/pubspec.yaml` 的版本和构建号，撰写 `docs/releases/vX.Y.Z.md`。签名说明由发布任务添加。
2. 推送 main，确认两端的测试和打包均通过。Windows 会完整解压后启动程序，macOS 会运行原生测试、检查通用架构、挂载 DMG 并校验签名。
3. 选择下列一种发布方式。需要 Apple Development 签名时，必须在推送标签前准备签名草稿。

## 全云端 Alpha

无需自备 Mac。先在目标提交创建统一标签。

```sh
git tag -a v0.2.0 -m "AI 一小 v0.2.0 Alpha"
git push origin refs/tags/v0.2.0
```

GitHub Actions 在两个平台构建成功后创建一份预发布草稿，包含 Windows x64 ZIP、macOS 通用 DMG 和两个同名 SHA-256 文件。Windows 未签名。macOS 使用 ad hoc 签名，仅验证包的完整性，不提供 Apple 开发者身份认证，也没有公证，系统可能阻止启动。

确认接受该签名方式后，在 Actions 选择 Desktop CI and release → Run workflow，选择同一个版本标签，勾选 `publish_ad_hoc_alpha`。也可以执行以下命令。

```sh
gh workflow run desktop.yml --ref v0.2.0 -f publish_ad_hoc_alpha=true
```

该操作重新构建两端，并使用本次运行的产物更新草稿。校验通过后一次性公开为 Pre-release。分支上的手动运行即使勾选也不会发布。

## Apple Development 签名 Alpha

延续 v0.1.0 的签名方式。签名 Mac 需要 Xcode、Flutter 3.44.3、gh 和钥匙串中的开发者私钥。使用 `security find-identity -v -p codesigning` 确认证书。仓库变量 `MACOS_SIGNING_CERT_SHA1` 只保存公开指纹。

在干净且已推送的 main 上运行以下命令，示例版本号需替换为尚未创建的标签。

```sh
tag=v0.2.0
scripts/stage-macos.sh "$tag"
git tag -a "$tag" -m "AI 一小 $tag Alpha"
git push origin "refs/tags/$tag"
```

CI 会下载草稿中的 DMG 及校验文件，检查版本、架构、应用、内嵌框架和 DMG 的证书指纹，追加 Windows 包与校验文件，再发布。开发者签名校验失败时流程停止，不会切换到 ad hoc 签名。

## 验收与重试

发布任务检查草稿目标提交、四个附件的名称和 GitHub SHA-256 摘要。已公开的 Release 不会被覆盖。网络故障可重跑失败任务。如果代码需要改动，使用新版本，不移动公开标签。

发布后检查两端下载和安装，更新中英文 README 的版本、签名说明和下载入口。保留历史下载链接。长期稳定性验证见 [常驻采样与恢复检查](technical-design.md#复测方法)。
