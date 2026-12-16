# AI 一小 · 实时教室

在仓库根目录运行 `node experiments/orca_live/server.cjs`，浏览器打开 [本机实时教室](http://127.0.0.1:8766/)。本机需启动 Orca 并在 PATH 中提供 orca。已用 Node 26 和 Orca 1.4.232 检查。按 Ctrl+C 停止。

页面可见时每 2.5 秒调用 worktree ps 和 terminal list，隐藏时停止轮询。工作区、标签页及分屏标识必须唯一匹配。未匹配的角色显示为灰色，点击已连接角色才会执行 terminal switch。工作区已读的完成状态保留展示，归入需要关注的完成状态按工作区 unread 判断。

服务只监听本机回环地址，使用固定静态文件列表。CLI 输出仅在内存中处理，浏览器收到会话摘要，不含提示词、终端正文或句柄。本机其他进程仍可调用接口。模拟教室链接依赖另外启动的静态服务 `python3 -m http.server 8765 --bind 127.0.0.1 --directory experiments/m0`。

运行 `node --test experiments/orca_live/test.cjs` 和 `node experiments/m0/doll/test.cjs` 检查适配器与动画。跳转测试使用模拟回执。
