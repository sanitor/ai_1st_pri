# M11 · 来源验收矩阵

更新于 2026-12-31。以[来源清单](../apps/desktop/sources/catalog.json)为功能上限。只有客户端提供足够的定位和请求依据，气泡才提供操作。下表记录已取得的证据，空缺保留为待验。

| 来源 | macOS arm64 | Windows x64 | Ubuntu x64 |
| --- | --- | --- | --- |
| Orca · Codex | 1.4.319 隔离终端自填、异步单选、长回复追问、同工作树抢答和过期点击通过 | 1.4.314 已测重连，终端交互待验 | 待逐项验收 |
| Orca · Claude Code | 1.4.319 隔离终端自填、追问通过。单次创建文件允许与拒绝均核对了实际文件状态 | 待验 | 待验 |
| Orca · OpenCode | 1.4.319 隔离终端自填、追问通过。无法确认授权菜单时跳回 | 待验 | 待验 |
| Orca · DSH | 已核对排队版式，需实际回执 | 待验 | 待验 |
| ThinkRail 0.5.0 | 桌面包内置服务单选、多选、追问、重复提交拒绝通过。普通扩展对话框及窗口定位待验 | 已验证同工作区两个聊天的定位，写入待验 | 待验 |
| T3 Code 0.1.17 | CLI 及守护进程读取、完成标识、追问、新轮次和拒绝旧点击通过。窗口定位待验 | 桌面端及 npm CLI 读取、线程定位已验，追问待验 | 待验 |
| 本地 Codex | ChatGPT 26.1215.61830 环境，索引读取通过，协议跳转待验 | ChatGPT 26.1215.5372.0 定位及无协议回退已验 | 待验 |

Windows 证据来自[既有记录](orchestrators.md#2026-12-20-windows-x64--桌面验证)。Ubuntu 桌面运行通过不代表每个来源均完成交互验收。macOS 本轮对运行中的 Orca 和本地 Codex 仅取关闭摘录的快照，确认没有摘要、回复、会话标题或交互请求。写入测试均使用隔离项目和本机模拟模型。

## 逐项检查

每一格按下列清单记录系统、客户端版本、操作结果和降级行为。只读来源仍需检验不能写入。截图使用虚构项目。

| 检查 | 通过条件 |
| --- | --- |
| 首次连接 | 缺失依赖时给出下载入口，重大版本不匹配时阻止接入，次版本变化时警告 |
| 状态 | 两名成员独立切换工作、等待、完成、已读、失败和离线。新结果重新亮灯。切换来源后不串状态 |
| 气泡 | 对话名、消息角色、长正文、表格和文件路径可辨。关闭摘录后无正文、答题入口和迟到数据 |
| 跳转 | 最小化后恢复到指定会话。重名时核对目标，无法确定时提示 |
| 答题和追问 | 单选、多选、自填、追加各验证回执。原端抢答、同项目并发、双击和超时均无误投、无重复 |
| 权限 | 只开放可完整复核的一次性判断，拒绝与允许分别验证。敏感或未知请求留在原会话 |
| 恢复 | 客户端退出、重启或切源时旧请求失效。离线期间不把草稿转给其他成员 |

## 已知边界和复跑

- ThinkRail 依赖客户端提供的对话框 ID 或工具调用 ID。单独验证普通扩展的 input 和 select。
- T3 列表没有已读回执，连续观察时在本机消灯。CLI 的 thread send 可能回答当前问题，缺少指定请求 ID 的保证。等待期间只允许跳转。
- 本地 Codex 索引不能区分处理中与等待确认，不写 SQLite，不启动另一个进程代答。
- [Orca 隔离回放](orca-questions.md)、[ThinkRail 回放](../experiments/orca_actions/thinkrail_replay.cjs)、[T3 回放](../experiments/orca_actions/t3_replay.py)。从仓库根目录运行以下命令，安装位置按实际调整。

```sh
python3 experiments/orca_actions/interaction_replay.py
python3 experiments/orca_actions/interaction_replay.py --queued
python3 experiments/orca_actions/interaction_replay.py --race
python3 experiments/orca_actions/interaction_replay.py --history
node experiments/orca_actions/thinkrail_replay.cjs /Applications/ThinkRail.app
node experiments/orca_actions/thinkrail_replay.cjs /Applications/ThinkRail.app --multi
python3 experiments/orca_actions/t3_replay.py --cli /path/to/t3
```
