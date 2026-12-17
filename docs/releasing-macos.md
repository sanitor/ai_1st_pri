# macOS Alpha 发布

GitHub Actions 在 main、面向 main 的 PR、v 开头的标签及手动触发时运行。验证包括纸娃娃与浏览器适配器测试、Flutter 分析与测试、macOS 原生测试、双架构 Release 构建和 DMG 校验。只有版本标签推送能进入发布任务。

## 本机准备

使用 Flutter 3.44.3、Xcode、gh 和已登录的 GitHub 账号。开发者在本机钥匙串保管签名私钥，通过 `security find-identity -v -p codesigning` 查询证书指纹。仓库的 Actions 变量 MACOS_SIGNING_CERT_SHA1 保存获准签名的公开证书指纹。不要上传私钥。Alpha 采用 Apple Development 签名，未公证。

## 发版流程

1. 更新 Flutter 工程 pubspec.yaml 中的版本，新增对应的 docs/releases/vX.Y.Z.md。核实签名类型、已知限制和版本号，提交并推送 main。
2. 在干净的 main 分支执行下列命令，用实际版本替换示例值。脚本核对 HEAD、版本和签名，在本机打包并上传 GitHub 预发布草稿。

```sh
tag=v0.1.0
scripts/stage-macos.sh "$tag"
```

3. 确认草稿的目标提交、说明、DMG 和校验文件。用同一个提交打标签并推送。

```sh
git tag -a "$tag" -m "AI 一小 $tag macOS Alpha"
git push origin "refs/tags/$tag"
```

4. 等待 macOS CI and release。CI 重新编译测试。CD 从草稿取回两个文件，独立检查提交、版本、架构、SHA-256、挂载和签名，核对 App、框架和 DMG 的签名证书后才公开为 Pre-release。未签名的 CI 构建不会发布。

若验证失败，先检查日志和草稿。附件有误时，从相同提交重新签名，替换草稿附件后只重跑失败任务。若须改动代码，使用新版本。不要移动已发布的版本标签。

## 发布前常驻验收

对候选 Release 执行 [48 小时常驻采样和恢复检查](technical-design.md#复测方法)，记录实际覆盖时间及异常。日常开发阶段约 1 小时采样即可。
