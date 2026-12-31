# Contributing to AI First Pri · 参与 AI 一小

Start with the [roadmap](ROADMAP.md), [architecture](docs/architecture.md) and [desktop setup](apps/desktop/README.md). The shipping app is in `apps/desktop`. Keep changes focused so they can be reviewed and reverted independently.

先看[路线图](ROADMAP.md)、[软件架构](docs/architecture.md)和[桌面开发环境](apps/desktop/README.md)。当前发布入口在 `apps/desktop`。每个任务独立提交，方便审阅和回退。

## Check your change · 本地验证

From `apps/desktop`, with Godot and the model dependencies installed, run the relevant checks. The full suite needs a graphical desktop.

在 `apps/desktop` 安装好 Godot 和模型依赖后运行相关检查。完整回放需要图形桌面。

```sh
node --test tests/sources.test.cjs tests/actions.test.cjs tests/questions.test.cjs
python3 verify_classroom.py
```

- **Sources** · Follow the [plugin contract](docs/orchestrators.md) and [acceptance matrix](docs/source-acceptance.md). Test with isolated sessions. Cover stale clicks, disabled excerpts and unavailable clients. Never send input to another person's live session.
- **Visual changes** · Include before and after captures from the [offline demo](apps/desktop/tools/README.md). Check small and large sizes, both docking edges and transitions. Test both English and Chinese.
- **Pull requests** · State which platforms and versions you tested and what remains unverified. Keep private transcripts, credentials, real desktop screenshots, local settings and generated builds out of Git and public reports.

接入来源时请遵循[插件约定](docs/orchestrators.md)和[验收矩阵](docs/source-acceptance.md)，使用隔离会话覆盖过期点击、关闭摘录和客户端不可用的情况。视觉改动请附虚构项目的前后对照，检查大小缩放、两侧停靠、动作过渡和中英文排版。提交时说明已测与未测的平台和版本。请勿上传真实会话、凭据、工作桌面截图、本机配置或构建产物。
