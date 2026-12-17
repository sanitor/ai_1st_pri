# 切换编排器

以下功能适用于当前源码构建。v0.1.0 安装包仅支持 Orca。

打开齿轮，在「会话来源」选择一项。首次启动默认使用 Orca。选择立即生效，下次启动直接读取上次的来源。即使连接失败，也只重试当前来源。返回原来的编排器后，项目服装和成员外观仍会保留。

| 来源 | 准备工作 | 点击学生 |
| --- | --- | --- |
| Orca | 启动 Orca 并启用 CLI | 重新确认终端对应关系，切换后尝试唤起 Orca 窗口 |
| ThinkRail（实验） | 启动本机 CLI 的浏览器服务，监听 localhost 的默认端口 24242（IPv4 或 IPv6） | 浏览器打开该项目、工作区和会话 |
| T3 Code（实验） | 确保桌面进程能找到 t3，在设置中选择一个或多个项目目录 | 本机环境匹配时打开本地线程，否则使用 CLI 提供的官方链接。没有有效链接时仍可查看状态 |

T3 Code 再次选择目录会替换整份列表，取消选择会保留原值。目录路径保存在本机。应用依次查找用户目录下的 .local/bin 和 .t3/bin、Homebrew 的常见安装目录及进程 PATH。任一目录查询失败时保留上次完整画面，标记离线并重试。项目名取目录末级名称。

T3 Code 点击时会查询本机 127.0.0.1:3773 的 `/.well-known/t3/environment`。只有环境 ID 与官方 HTTPS 链接完全相同时才替换网址的来源，保留完整线程路径。浏览器需先与该服务配对，应用不读取或保存配对凭据。

ThinkRail 暂未覆盖自定义端口和桌面端专用服务。T3 Code 和 ThinkRail 当前读取列表元数据，能显示标题时保留标题。来源没有提供回复时，气泡会注明缺少总结。缺少未读标记时，完成的学生托腮休息，气泡仅显示已完成。

## 版本校验

当前基准为 Orca 1.4.232、ThinkRail 0.5.0 和 T3 Code CLI 0.1.16。主版本不同会显示错误并阻止读取与跳转。次版本不同会显示警告，仍可使用。补丁版差异不影响使用。无法识别版本时暂停连接并重试。切换来源或恢复兼容后，旧提示自动清除。

## 开发与验证

- [SessionAdapter](../experiments/flutter_overlay_spike/lib/session.dart) 约定读取快照、定位会话和释放资源。新增适配器在 [createSource](../experiments/flutter_overlay_spike/lib/sources.dart) 注册。项目及成员身份使用来源和实例区分，Orca 保留原有存储键。
- [SessionFeed](../experiments/flutter_overlay_spike/lib/session_feed.dart) 只管理一个实例，成功后间隔 2.5 秒重读，失败后间隔 5 秒重试。切换和休眠会关闭连接、停止本应用拉起的查询命令并作废过期结果。唤醒时重新加载。定位会话前由适配器复核目标。
- ThinkRail 按 [WebSocket 协议](https://github.com/JetBrains/thinkrail/blob/4839f5bf675f13db0381992203ce57e39470a806/packages/contracts/src/wsProtocol.ts) 读取 server.welcome、session.stateList 和 workspace.list。状态见 [SessionState](https://github.com/JetBrains/thinkrail/blob/4839f5bf675f13db0381992203ce57e39470a806/packages/contracts/src/piProtocol.ts)。
- T3 Code 按 [CLI](https://github.com/pingdotgg/t3code/blob/44f7594e0e3f2c84ece9b60102dfe116aa9cffba/apps/server/src/cli/thread.ts) 调用 `t3 thread list --project <目录> --json`。仅接受与线程 ID 一致的 [T3 线程链接](https://github.com/pingdotgg/t3code/blob/44f7594e0e3f2c84ece9b60102dfe116aa9cffba/packages/shared/src/threadLinks.ts)。等待输入优先于运行状态，跳过已归档和子代理线程。
- [适配器测试](../experiments/flutter_overlay_spike/test/sources_test.dart) 使用本机临时 WebSocket 服务和模拟 CLI。[界面测试](../experiments/flutter_overlay_spike/test/classroom_test.dart) 覆盖快速切换、配置恢复、目录选择、外观隔离、语言切换及休眠恢复。

## 2026-12-17 macOS 实机记录

在 Apple Silicon Mac 上运行本机 Orca 和两个经过官方 SHA-256 校验的 CLI 发行包。ThinkRail 和 T3 Code 使用临时 HOME、测试仓库及本地模型响应服务。浏览器使用 Chromium 打开适配器复核后输出的链接。没有使用付费模型或真实用户项目来生成测试回复。

| 版本 | 实测结果 |
| --- | --- |
| Orca 1.4.232 | 8 个项目、11 个会话、10 个可定位终端。聚焦当前会话成功，原生唤起检查确认窗口可见。真实回执位于 result.focus，已兼容旧格式。 |
| [ThinkRail 0.5.0](https://github.com/JetBrains/thinkrail/releases/tag/v0.5.0) | 默认服务只监听 IPv6。一个项目两条会话，观察到工作中、完成未读和已读。聊天链接显示对应任务与回复。打开其中一条后，另一条仍未读。重启服务后自动恢复两条。 |
| [T3 Code 0.1.16](https://github.com/pingdotgg/t3code/releases/tag/v0.1.16) | 一个项目一条 Codex 线程。观察到运行和完成，未读未知。配对本机浏览器后通过适配器生成的链接查看原线程和回复。重启服务后自动恢复一条。 |

Flutter 实机测试通过设置面板按 Orca → ThinkRail → T3 Code → Orca 切换，核对适配器释放和实际桌牌。独立运行 SessionFeed 经五次切换后检查来源及会话身份。未主动退出用户正在使用的 Orca，未强制系统休眠。ThinkRail 与 T3 Code 的桌面专用模式、非默认端口及 T3 云端账号跳转未覆盖。本次使用浏览器直接验证链接，未验证 macOS 默认浏览器的配对情况。

### 重跑只读切换检查

三项服务均已运行、各有可见会话、T3 项目已添加时，在 Flutter 工程目录执行以下命令。该测试不会主动创建线程、跳转或修改应用设置。离线单元测试不会执行它。

```sh
AI1_T3_PROJECT="/absolute/path/to/a/t3/project" flutter test --no-pub integration/switch_test.dart
```


## 2026-12-17 Windows x64 实机记录

使用 Flutter 3.44.8、Orca 1.4.232 和经 GitHub Release SHA-256 校验的 ThinkRail 0.5.0、T3 Code 0.1.16 Windows CLI。两个实验服务使用独立数据目录、临时项目和空会话，无需向模型发送消息。

- `integration/switch_test.dart` 通过 Orca → ThinkRail → T3 Code → Orca 的界面切换，检查了桌牌和旧适配器释放。
- Orca 确认了本项目的终端切换。ThinkRail 和 T3 Code 经适配器重新校验后，目标本地地址均返回 HTTP 200。该项用 HTTP 检查替代默认浏览器启动，未覆盖浏览器配对和页面内定位。
- 混合 DPI 多屏、系统休眠以及长时间运行仍需验证。
