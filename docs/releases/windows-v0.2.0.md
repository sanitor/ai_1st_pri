## Windows x64 Alpha

下载 ZIP，完整解压到可写目录，运行 `ai_1st_school_overlay.exe`。请保留同目录的 DLL 和 data 文件夹。此版本未签名，需要 Microsoft Visual C++ 2015–2022 x64 运行库。可用 `Get-FileHash` 与附带的 SHA-256 文件核对。

- 主屏右侧悬浮教室，支持项目展开、悬停摘要、仅看需关注、缩放和学生换装。
- 支持系统语言、简体中文、英文，可关闭任务摘要。
- 默认使用 Orca。先启动 Orca 并启用 CLI。ThinkRail 和 T3 Code 属于实验功能，分别需要本地服务和 PATH 中的 t3 CLI。
- Windows 实测通过 Orca 1.4.232、ThinkRail 0.5.0、T3 Code 0.1.16 的会话切换。已验证 Orca 终端跳转和两个本机服务的目标地址。浏览器配对、混合 DPI 多屏尚未验证。

Extract the entire ZIP and run `ai_1st_school_overlay.exe`. This unsigned x64 build requires the Microsoft Visual C++ x64 runtime. Start Orca with its CLI enabled. ThinkRail and T3 Code are experimental. This release contains Windows binaries only.
