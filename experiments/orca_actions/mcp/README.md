# 归档的 MCP 实验

这里保留 M8.6 的 stdio 服务、临时套接字和测试适配器。它们不随桌面版打包，不再由设置开关调用。当前方案见[Orca 终端答题](../../../docs/orca-questions.md)。

在仓库根目录用 `node --test experiments/orca_actions/mcp/questions.test.cjs` 复跑隔离测试。旧的三客户端演示为 `python3 experiments/orca_actions/mcp_replay.py`。它走本目录的回放适配器，不代表桌面版的实际提交路径。
