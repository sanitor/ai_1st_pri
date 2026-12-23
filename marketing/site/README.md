# AI 一小项目首页

从仓库根目录执行 `python3 marketing/preview.py` 构建双语首页并打开内部审稿页。单独构建可执行 `python3 marketing/site/build.py`。英文入口是 `dist/pages/index.html`，中文入口是 `dist/pages/zh.html`。审稿页中的完整版短片需要按[制作记录](../film/README.md)导出到本机。公开首页使用无声摘录。

GitHub Pages 的静态站点根目录只需包含 `dist/pages/` 的内容。内部审稿页和原始录制留在本地。构建不会发布页面或修改仓库 About。

- 编辑 `page.html` 的双语文案。双中括号内的竖线分隔英文和中文。下载地址读取根目录的 `VERSION`，发布前确认 Release 中有对应的 DMG 和 ZIP。
- 首页五位同学来自 Godot 演示帧 `apps/desktop/.godot/readme/slow/180.png`，原帧保存在 `desks.png`。
- 来源清单读取 `apps/desktop/sources/catalog.json`。变更来源时同步更新 `support.py` 的图标和状态、双语 README 与替代文本。运行 `python3 marketing/site/support.py` 生成两份 README 图，再构建页面。窄屏图由页面构建生成。
