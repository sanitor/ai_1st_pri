# Mac App Store 发行调研与 SPI 申请记录

**2026-12-22 · 首次投递失败，已重发非正式资格咨询，送达尚未确认。** 尚未获得董事会成员引荐，也未递交正式申请。

AI First Pri 的目标是保持免费开源，优先通过 Mac App Store 发行。希望项目保留现有 GitHub 仓库，由 GitHub Actions 提交版本，Apple 审核通过后自动上架。当前 [Beta 发布流程](releasing.md) 仍使用 ad hoc 签名的 DMG，未经 Apple 公证。

## 为什么先联系 SPI

[Apple 年费豁免](https://developer.apple.com/help/account/membership/fee-waivers)由符合条件的组织申请，个人项目免费开源本身不能获得豁免。选择合作方时，需要分别确认商店发行资格、费用和每次发布所需的授权。

| 渠道 | 已核实的情况 | 对本项目的意义 |
| --- | --- | --- |
| Software in the Public Interest（SPI） | [Apple 开发者主页](https://apps.apple.com/us/developer/software-in-the-public-interest-inc/id1549447912)列有 Mac 应用。[2022 年董事会纪要](https://www.spi-inc.org/meetings/minutes/2022/2022-06-13/)记录了关联项目共享 Apple 账号及分摊年费的安排。 | 有实际发行先例，优先咨询。加入及维持关联项目身份免费，当前 Apple 费用和账号开放范围待确认。 |
| Apache Software Foundation | [ASF 确认获得 Apple 年费豁免](https://infra.apache.org/apple-dev-program.html)，参与者需具备 ASF 项目提交者身份并申请授权。 | 采用 Apache 2.0 许可证不自动获得资格。加入 [Apache 孵化器](https://incubator.apache.org/guides/proposal.html)涉及社区治理，暂不作为近期发布路径。 |
| Mac Admins Open Source | [接纳条件](https://macadmins.io/project-onboarding/)要求项目与 Mac 管理工作相关，并迁移仓库。 | 与开发者桌面工具定位不符，也未确认提供商店发行。 |
| 独立账号与定向赞助 | [Apple 个人注册](https://developer.apple.com/help/account/membership/program-enrollment/)会公开销售者法定姓名，标准年费为 99 美元或当地等值金额。 | 若组织合作不可行，可寻求年费赞助，保留独立发布权限。 |

截至调研日，尚未找到公开提供在线登记、一次项目审核和后续自动提交 Mac App Store 全套服务的公益机构。

## SPI 资格评估

按 [SPI 关联项目申请指南](https://www.spi-inc.org/projects/associated-project-howto/)整理。以下是项目自评，最终由董事会判断。指南未列出最低用户数、星标数或贡献者人数。

| 评估项 | 2026-12-21 的证据与缺口 |
| --- | --- |
| 自由软件社区 | [源码公开](https://github.com/sanitor/ai_1st_pri)，采用 [Apache 2.0](../LICENSE)，提供中英文说明、构建脚本和测试。 |
| 开发社区与发布历史 | 已有 Windows 和 macOS [持续集成](../.github/workflows/desktop.yml)，共 6 个[公开预发布版本](https://github.com/sanitor/ai_1st_pri/releases)，最新为 v0.6.1 Beta。GitHub 仅列出 1 位贡献者，社区仍处于早期。 |
| 用户覆盖与影响力 | 支持[四种本地来源](orchestrators.md)，但缺少可靠的用户规模和行业影响力证据。下载和克隆次数不能直接当作用户数。 |

## 申请进度

2026-12-21 已向 [SPI 董事会](https://www.spi-inc.org/contact/)（`board@spi-inc.org`）发送邮件，已核对发件记录。主题为 `AI First Pri - SPI associated project inquiry and Mac App Store distribution`。邮件附有公开仓库及发布页链接，并说明了项目规模和沙盒适配进度。

- 2026-12-21 21:05（北京时间）收到退信。发件服务器无法连接收件服务器，状态码为 `4.4.1`，首次投递失败。
- 2026-12-22 10:32（北京时间）核对 SPI 官网地址后重发一次，更新至 7 个公开预发布版本，最新为 v0.6.2 Beta。已核对发件记录，尚无收件确认。

咨询内容包括以下问题。

- 是否适合成为关联项目，是否有董事会成员愿意引荐？如果时机尚早，需要补充哪些社区参与或使用证据？
- 新项目能否使用 SPI 的 Apple Developer 账号发行免费 Mac 应用？是否需要分摊会员费或其他发行费用？
- 能否保留现有仓库，在 SPI 的权限控制下通过 GitHub Actions 提交版本？每次发行需要哪些人工审批，能否在 Apple 审核通过后自动上架？

如获得引荐，向引荐人递交项目介绍、所需 SPI 服务、联络人及其替换规则，并如实披露已有合同、责任和未决诉讼（如有）。引荐人拟定决议后交董事会表决，通过后仍需项目正式接受邀请。

## 商店技术验证

发行主体确定后仍需满足 [Apple 审核指南第 2.4.5 和 4.2.3 条](https://developer.apple.com/app-store/review/guidelines/)。以下项目可以与资格评估并行验证。

- 验证 [App Sandbox](https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox) 下的 Godot 悬浮窗、内置 Node.js 和辅助进程，检查未安装编排器时能否提供独立可用的功能。
- 分别验证 Orca 和 T3 Code 的外部 CLI、Codex 目录授权与索引读取、ThinkRail 本地服务发现和辅助功能跳转。
- 待发行方确认授权范围后，验证 [App Store Connect API](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api) 提交及[审核通过后自动发布](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/select-an-app-store-version-release-option)。现有 GitHub Release 工作流尚未接入商店。
