<p align="center">
  <img src="apps/desktop/classroom.svg" width="104" height="104" alt="AI First Pri">
</p>
<h1 align="center">AI First Pri · AI 一小</h1>
<p align="center">
  <a href="apps/desktop/"><img alt="Godot 4.5.1" src="https://img.shields.io/badge/Godot-4.5.1-478CBF?logo=godotengine&amp;logoColor=white"></a>
  <a href="apps/desktop/sources/host.cjs"><img alt="Node.js 24" src="https://img.shields.io/badge/Node.js-24-43853D?logo=nodedotjs&amp;logoColor=white"></a>
  <img alt="v0.8.1 Beta" src="https://img.shields.io/badge/v0.8.1-Beta-E88B38">
  <img alt="macOS Apple Silicon" src="https://img.shields.io/badge/macOS-Apple_Silicon-333333">
  <img alt="Windows x64" src="https://img.shields.io/badge/Windows-x64-0078D4">
  <img alt="Ubuntu Linux x64" src="https://img.shields.io/badge/Ubuntu-x64-E95420">
  <a href="https://github.com/sanitor/ai_1st_pri/actions/workflows/desktop.yml"><img alt="Desktop CI" src="https://github.com/sanitor/ai_1st_pri/actions/workflows/desktop.yml/badge.svg?branch=main"></a>
  <a href="LICENSE"><img alt="Apache 2.0" src="https://img.shields.io/badge/License-Apache_2.0-147D72"></a>
</p>
<p align="center">
  English · <a href="README.zh-CN.md">简体中文</a> &nbsp; | &nbsp;
  <a href="https://sanitor.github.io/ai_1st_pri/">Interactive demo</a> · <a href="#download">Download</a> · <a href="#meet-your-agents">Customize</a> · <a href="#supported-systems-and-apps">Compatibility</a> · <a href="#development">Build</a>
</p>

<h2 align="center">The time you save is yours.</h2>

**AI First Pri turns your coding agents into a tiny 3D classroom along the right edge of your screen.** A glance tells you who’s working, who needs an answer and who has a result ready. You can stop checking each project in turn.

![Five agents move from the task list to desks on the right. Kite raises a pencil while the developer shops. She checks the results and returns to the bag.](docs/screenshots/slow.webp)

One column of desks leaves the rest of your screen free. Explore a technical idea, make weekend plans with a friend, or take your time choosing between mustard yellow and lake blue. When an agent asks which format to export, choose PNG in the bubble and get back to picking a color.

*The film uses the app’s 3D students and hover bubble. The flight to the desks is a film transition. The sessions and surrounding windows are fictional. The film shows a review in the original app.*

## Download

**AI First Pri v0.8.1 Beta** · [Release notes](docs/releases/v0.8.1.md) · [All releases](https://github.com/sanitor/ai_1st_pri/releases)

**Upgrading?** Click a student to expand a project, then click a member to keep them visible. Use **Open session** in the bubble to switch apps. Quit the previous version first.

| Platform | Download | Verify |
| --- | --- | --- |
| macOS 14+ · Apple Silicon · Metal | [Mac DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-macOS-arm64.dmg) | [SHA-256](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-macOS-arm64.dmg.sha256) |
| Windows x64 · Vulkan | [Portable ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Windows-x64-Portable.zip) | [SHA-256](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Windows-x64-Portable.zip.sha256) |
| Ubuntu 24.04 / 26.04 x64 · Vulkan | [AppImage](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Linux-x64.AppImage) | [SHA-256](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Linux-x64.AppImage.sha256) |

Install the first 0.8 build manually. The builds above support update checks, Beta / Stable channels and background downloads in App Settings. Choose Restart & update after verification. In-place updates on Windows and Linux are still being tested. [Update and network behavior](docs/desktop-updates.md)

Release packages include Godot and Node.js. Verify the matching SHA-256 before installing.

- **Mac** — Open the DMG and drag AI First Pri to Applications. This build is ad hoc signed and has no Apple notarization. macOS may block the first launch.
- **Windows** — Extract the Portable ZIP, keep `current` and `Update.exe`, then open the top-level `AI First Pri.exe`. Windows builds are unsigned.
- **Ubuntu / Linux** — Make the AppImage executable and open it. X11 and Wayland are supported. The TAR.GZ below also includes the GNOME extension and desktop installation scripts.

Manual updates · [Windows ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Windows-x64.zip) · [Linux TAR.GZ](https://github.com/sanitor/ai_1st_pri/releases/download/v0.8.1/AI-First-Pri-v0.8.1-Linux-x64.tar.gz)

**Try a fictional classroom.** Quit any running instance. On Mac, run `open -a "AI First Pri" --args --demo` in Terminal. On Windows, run `& ".\AI First Pri.exe" --demo` in PowerShell. On Ubuntu, run `./"AI First Pri" --demo` from the extracted TAR.GZ folder. The demo leaves your sessions and preferences untouched.

## A row for each project, or just one student

<img align="right" width="136" alt="One student under the wooden Orca sign in minimized mode" src="docs/screenshots/classroom/minimized.png">

**Development preview** · These features are on main and will be available after v0.8.1.

Drag the wooden sign to either edge of any display. A shadow shows where the classroom will land. Click the minus sign to keep just the student who needs you most. Click that student to return to their project.

Before sharing your screen, turn on **Privacy mode** in [App Settings](docs/screenshots/classroom/settings-app-en.png). Names become numbers and bubbles show only status and counts. Turning it on clears unsent drafts. Turning it off restores your previous excerpt and action preferences.

[Roadmap](ROADMAP.md) · [Source verification by platform](docs/source-acceptance.md)

<br clear="right">

## Answer from the desktop

1. **Check the result.** Hover over a student to read the latest reply and open supported project files such as images and PDFs in your system viewer.
2. **Reply in place.** Choose an answer or type one when available, then submit. After completion, try a follow-up like “Export another copy with a transparent background.”
3. **Get back to your day.** Mark the result read locally or step through waiting agents with the arrows.

| Source | Answer in the bubble | Follow up after completion |
| --- | --- | --- |
| Orca · Codex CLI, Claude Code, OpenCode | Depends on question type | Yes |
| ThinkRail | One question, single or multiple choices | Yes |
| T3 Code | Return to thread | Yes |
| Local Codex index | Read-only | Read-only |

**Task excerpts on hover** and **Bubble actions** are on by default for supported sources. Change them in Settings → App Settings. Turning off excerpts also pauses bubble actions. Sending affects real sessions and may use model credits. Use trusted sessions and avoid typing in the terminal during submission. One-time approval is limited to certain new text files in Claude Code through Orca. Windows device testing of bubble actions is pending. [Try the interactive example](https://sanitor.github.io/ai_1st_pri/#reply)

## Supported systems and apps

[Check actions for your client](docs/compatibility.md)

![macOS, Windows and Ubuntu are available. Orca is the default. T3 Code, ThinkRail and Codex in ChatGPT are experimental. Microsoft Copilot desktop is under evaluation.](docs/screenshots/support.svg)

Tested on Apple Silicon, Windows 11 x64, Ubuntu 24.04 (X11 / GNOME 46) and Ubuntu 26.04 (Wayland / GNOME 50). Some Mac session jumps and minimized-window restores still need validation. ThinkRail may require manual chat selection without Accessibility permission. On Linux, Orca discovery checks `/opt/Orca/orca-ide` and the Orca CLI shim while ignoring the GNOME screen reader at `/usr/bin/orca`.

Settings checks the selected app and its dependencies. Hover over **Show location** to see paths, or click it to reveal the installation in Finder or File Explorer. If the app is missing, open its official download page and choose **Check again** after installing.

Open **Settings → Source** to open rooms side by side. Each Orca host has a room. ThinkRail, T3 Code and local Codex each have one. Use **Find hosts** for paired Orca machines. Each room remembers its own dock and minimized state. Select the gear next to an app to configure it. The table lists tested versions. Minimum compatible versions have yet to be established.

| AI desktop app | Tested version | Connection and navigation |
| --- | --- | --- |
| Orca | 1.4.314 / 1.4.319 | Enable the Orca CLI. Use **Open session** to focus the matching terminal. The classroom reconnects if you start Orca later. |
| T3 Code (experimental) | 0.1.17 | Add folders already opened in T3 Code. Use **Open session** to open the desktop thread. |
| ThinkRail (experimental) | 0.5.0 | Start the stable desktop app. The classroom reads its built-in interface and prompts you to select a chat if it cannot verify a unique match. |
| Codex in ChatGPT (experimental) | ChatGPT 26.1215.5372.0 | Reads local Codex sessions. Click to open the thread or copy a resume command when the desktop protocol is unavailable. |

No separate browser service is required. Codex only shows local sessions. A running task may be waiting for confirmation. [Connection details and status mapping](docs/orchestrators.md)

**What’s next?** We’re investigating access to Cowork tasks in the standalone [Microsoft Copilot desktop app](docs/orchestrators.md#microsoft-copilot-桌面版预研), a separate product from GitHub Copilot. There is no release date yet.

Claude Code and OpenCode work through Orca. [Request a standalone integration for either client, Cursor or Gemini CLI.](https://github.com/sanitor/ai_1st_pri/issues/new)

## Read the room

| Working | Waiting for you | Unread result | Idle | Interrupted | Offline |
| :---: | :---: | :---: | :---: | :---: | :---: |
| ![Writing](docs/screenshots/states/desktop.webp) | ![Looking up with a question mark](docs/screenshots/states/waiting-desktop.webp) | ![Holding up a pencil with a light bulb](docs/screenshots/states/done-desktop.webp) | ![Resting a cheek on a hand](docs/screenshots/states/idle-desktop.webp) | ![A tangled scribble appears](docs/screenshots/states/error-desktop.webp) | ![Sleeping with a gently expanding nose bubble](docs/screenshots/states/sleep-desktop.webp) |

![Five animated students beside a code editor. Atlas pauses to ask about units. Hovering reveals the question, then the Kite team folds and expands.](docs/screenshots/hero.webp)

- **Hover for context.** See the status, project, agent and count. Scroll in the bubble, select text and press ⌘C or Ctrl+C to copy. Bubble and desk label text stays the same size as you zoom.
- **Manage alerts from the desktop.** With excerpts enabled, mark a result read or use the arrows in a waiting bubble to browse agents waiting for your reply. The counter between the arrows shows your position in that queue. The student and bubble change together without expanding the project. These actions only affect this desktop.
- **Choose who stays visible.** Click a student to expand their project. Click any member to fold the row and keep that student in view. Use **Open session** in the hover bubble to return to the AI app.
- **Keep your workspace clear.** The classroom stays in one column until you expand a project. Transparent areas pass clicks through. Scroll to resize. Pages appear only when the column runs out of room.
- **Find the next decision.** Enable **Needs attention only** to show projects with waiting agents, unread results or interruptions. The page indicator highlights activity on other pages.
- **Switch languages.** The app starts in Chinese on Chinese systems and English elsewhere. Use **中文** or **English** at the bottom of the settings sidebar to switch instantly. The × beside the gear quits the app.

> **Sharing your screen?** Turn off **Task excerpts on hover** before sharing. Project labels, workspaces and agent states can still be visible. Quit the overlay if those details are sensitive.

## Meet your agents

**Give each agent a face you recognize.** Right-click a student, or pick a project and member in **Settings → Appearance → Agent**. Try a haircut, change the eyes and expression, then turn the model to check the fit of the glasses and headphones.

![The English appearance editor cycles through hairstyles, eye colors, expressions, glasses, flowers and headphones, then rotates the 3D head.](docs/screenshots/editor.webp)

Choose from **[18 hairstyles](docs/screenshots/classroom/portrait-hair.png) and 10 hair colors**. Adjust eye size and spacing, then mix glasses, [hair clips](docs/screenshots/classroom/portrait-flower.png), [headphones](docs/screenshots/classroom/portrait-phones.png) and [masks](docs/screenshots/classroom/portrait-mask.png). Each category has five designs and its own color picker. Try a different style without losing your color. Undo, redo or randomize the draft before saving. Only the selected student's look changes.

### One uniform per project

![Changing Kite's shirt, trousers and shoes updates its three students together. Atlas and Bloom keep their colors.](docs/screenshots/uniform.webp)

Watch the three **Kite** students change together while **Atlas** and **Bloom** keep their colors. In [**Appearance → Project**](docs/screenshots/classroom/settings-project.png), drag to rotate the 3D preview and mix styles and colors for tops, pants and shoes. [Track and sailor sets](docs/screenshots/classroom/settings-locked.png) pick matching pants automatically. You can still choose the shoes. New students inherit the uniform and get an individual look. The app remembers those choices locally.

## Development

Use Godot 4.5.1, Python 3.11 and Node.js 24. Follow the [macOS](apps/desktop/README.md#macos), [Ubuntu / Linux](apps/desktop/README.md#ubuntu--linux) or [Windows](apps/desktop/README.md#从源码运行) setup guide, then run `python verify_classroom.py` in `apps/desktop`.

[Architecture](docs/architecture.md) · [Record demos](apps/desktop/README.md#readme) · [Plugin interface](docs/orchestrators.md#插件接口) · [CI](.github/workflows/desktop.yml) · [Packaging and releases](docs/releasing.md) · [Apache 2.0](LICENSE)

[Report a bug or suggest a feature](https://github.com/sanitor/ai_1st_pri/issues). Include the app version, OS build, display scaling and session source. Remove private names, paths and conversations from screenshots.
