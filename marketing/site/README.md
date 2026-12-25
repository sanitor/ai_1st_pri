# AI 一小项目首页

从仓库根目录执行 `python3 marketing/preview.py` 构建双语首页并打开内部审稿页。单独构建可执行 `python3 marketing/site/build.py`。英文入口是 `dist/pages/index.html`，中文入口是 `dist/pages/zh.html`。审稿页中的完整版短片需要按[制作记录](../film/README.md)导出到本机。公开首页使用无声摘录。

GitHub Pages 的静态站点根目录只需包含 `dist/pages/` 的内容。内部审稿页和原始录制留在本地。构建不会发布页面或修改仓库 About。

- 编辑 `page.html` 的双语文案。双中括号内的竖线分隔英文和中文。下载地址读取根目录的 `VERSION`，发布前确认 Release 中有对应的 DMG 和 ZIP。
- 首页五位同学来自 Godot 演示帧 `apps/desktop/.godot/readme/slow/180.png`，原帧保存在 `desks.png`。
- 来源清单读取 `apps/desktop/sources/catalog.json`。变更来源时同步更新 `support.py` 的图标和状态、双语 README 与替代文本。运行 `python3 marketing/site/support.py` 生成两份 README 图，再构建页面。窄屏图由页面构建生成。

## 发布到 GitHub Pages

[英文首页](https://sanitor.github.io/ai_1st_pri/)和[中文首页](https://sanitor.github.io/ai_1st_pri/zh.html)由 `gh-pages` 分支根目录提供。互动演示使用本地状态和虚构的 Atlas 项目，不读取会话或上传选择。浏览器禁用脚本时仍可直接下载。

先确认对应的 Beta 已公开且两个下载链接有效。以下命令在临时目录检出站点分支，只复制本次构建生成的公开文件。执行前确保当前目录是项目根目录。

```sh
python3 marketing/site/build.py
site=$(mktemp -d)
git clone --single-branch -b gh-pages "$(git remote get-url origin)" "$site"
cp dist/pages/{.nojekyll,index.html,zh.html,style.css,desks.png,icon.svg,support.svg,support-zh.svg,mobile.svg,mobile-zh.svg,hero.webp,slow.webp,editor.webp,uniform.webp,waiting-desktop.webp,done-desktop.webp} "$site/"
git -C "$site" add -A
git -C "$site" diff --cached --stat
git -C "$site" commit -m "Publish AI First Pri v$(cat VERSION) site"
git -C "$site" push origin gh-pages
```

发布后检查两种语言的 `#reply` 和 `#download`。两种格式都应能提交、显示对应扩展名并重试。窄屏下确认语言切换、演示和下载按钮可见。
