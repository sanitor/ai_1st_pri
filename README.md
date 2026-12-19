<p align="center">
  <img src="apps/desktop/classroom.svg" width="104" height="104" alt="AI 1st Pri.">
</p>
<h1 align="center">AI 1st Pri. · AI 一小</h1>
<p align="center">
  <a href="apps/desktop/"><img alt="Godot 4.5.1" src="https://img.shields.io/badge/Godot-4.5.1-478CBF?logo=godotengine&amp;logoColor=white"></a>
  <a href="apps/desktop/orca_bridge.cjs"><img alt="Node.js 24" src="https://img.shields.io/badge/Node.js-24-43853D?logo=nodedotjs&amp;logoColor=white"></a>
  <a href="apps/legacy/"><img alt="Flutter Legacy" src="https://img.shields.io/badge/Flutter-Legacy-1769AA?logo=flutter&amp;logoColor=white"></a>
  <a href="https://github.com/sanitor/ai_1st_pri/actions/workflows/desktop.yml"><img alt="Desktop CI" src="https://github.com/sanitor/ai_1st_pri/actions/workflows/desktop.yml/badge.svg?branch=main"></a>
  <a href="LICENSE"><img alt="Apache 2.0" src="https://img.shields.io/badge/License-Apache_2.0-147D72"></a>
</p>
<p align="center">
  English · <a href="README.zh-CN.md">简体中文</a> &nbsp; | &nbsp;
  <a href="#download">Download</a> · <a href="#meet-your-agents">Customize</a> · <a href="#legacy-2d">Legacy 2D</a> · <a href="#development">Build</a>
</p>

<p align="center"><strong>See which coding agent needs you without leaving your editor.</strong></p>

![Five animated students beside a code editor. Atlas pauses to ask about units. Hovering reveals the question, then the Kite team folds and expands.](docs/screenshots/hero.webp)

**Atlas needs a decision. Kite has a result ready.** You can tell at a glance while you work on something else. Each student is a coding agent, each desk label is a project, and clicking a student takes you back to their Orca tab.

*Recorded in the English 3D interface with fictional sessions and an illustrated desktop.*

## Download

**v0.4.0 Alpha**

| Edition | Platform | Download | Launch |
| --- | --- | --- | --- |
| [3D · Godot](apps/desktop/) | Windows x64 | [3D ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.4.0/AI-1st-Pri-3D-v0.4.0-Windows-x64.zip) | `AI-1st-Pri.exe` |
| [Legacy · 2D](apps/legacy/) | Windows x64 | [Legacy ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.4.0/AI-1st-Pri-Legacy-v0.4.0-Windows-x64.zip) | `ai_1st_school_overlay.exe` |
| [Legacy · 2D](apps/legacy/) | macOS · Apple Silicon & Intel | [Legacy DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.4.0/AI-1st-Pri-Legacy-v0.4.0-macOS-universal.dmg) | AI 一小 Legacy |

[Release notes and SHA-256 checksums](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.4.0) · [Earlier releases](https://github.com/sanitor/ai_1st_pri/releases) · [Release process](docs/releasing-macos.md)

<details>
<summary>Previous downloads</summary>

[3D & Legacy · v0.3.0](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.3.0)

**[Download Windows x64 · v0.2.0 ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/windows-v0.2.0/AI-1st-Pri-v0.2.0-Windows-x64.zip)** · **[Download macOS · v0.1.0 DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.1.0/AI-1st-Pri-v0.1.0-macOS-universal.dmg)**

</details>

### Try the classroom in 30 seconds

Extract the **3D Windows ZIP** with its `runtime` folder. Open PowerShell in the extracted folder and run

```powershell
.\AI-1st-Pri.exe --demo
```

Click a nameplate to open a row. Click a student to cycle through the five states, or right-click to try the appearance editor. The demo uses fictional projects, leaves your preferences alone and works without Orca.

**Connect real sessions** by starting Orca with its CLI enabled and `orca` on PATH. Start an agent, then launch `AI-1st-Pri.exe` without arguments. The 3D edition requires Vulkan. Godot and Node.js are bundled. Click a student to open their Orca tab, or click the nameplate to see the whole project. Press Ctrl + right-click to quit.

> Both Windows packages are unsigned. The macOS app is ad hoc signed, without a verified Developer ID or Apple notarization. Check the published SHA-256 before opening a download.

## Meet your agents

**Give each agent a face you recognize.** Right-click a student, or pick a project and member in Settings. Try a haircut, change the eyes and expression, then turn the model to check the fit of the glasses and headphones.

![The English appearance editor cycles through hairstyles, eye colors, expressions, glasses, flowers and headphones, then rotates the 3D head.](docs/screenshots/editor.webp)

Choose from **6 hairstyles, 10 hair colors and 5 frame styles**. Adjust eye size, spacing and tilt. Layer a flower and headphones over the glasses. Undo, redo or randomize the draft before saving. Only the selected student's look changes.

### One uniform per project

![Changing Kite's shirt, trousers and shoes updates its three students together. Atlas and Bloom keep their colors.](docs/screenshots/uniform.webp)

Watch the three **Kite** students change together while **Atlas** and **Bloom** keep their colors. Each project gets its own shirt, pants and shoes. New students inherit the uniform and get an individual look. The app remembers those choices locally.

## Read the room

| Working | Waiting for you | Unread result | Idle | Interrupted |
| :---: | :---: | :---: | :---: | :---: |
| ![Writing](apps/desktop/desktop.webp) | ![Resting a cheek on a hand](apps/desktop/waiting-desktop.webp) | ![Holding up a pencil with a light bulb](apps/desktop/done-desktop.webp) | ![Looking around](apps/desktop/idle-desktop.webp) | ![A tangled scribble appears](apps/desktop/error-desktop.webp) |

- **Hover for context.** See the state, agent, workspace and pending count. Turn on **Task excerpts on hover** to read a short question or reply when available.
- **Click to return.** Clicking a student opens their linked Orca tab. The wooden nameplate expands the project to the left. Click it again to fold the row.
- **Keep your workspace clear.** The classroom stays in one column until you expand a project. Transparent areas pass clicks through. Scroll to resize. Pages appear only when the column runs out of room.
- **Find the next decision.** Enable **Needs attention only** to show projects with waiting agents, unread results or interruptions. The page indicator highlights activity on other pages.
- **Switch languages.** The 3D edition starts in Chinese on Chinese systems and English elsewhere. Use **中文** or **English** beside the settings title to switch instantly. The × beside the gear quits the app.

> **Sharing your screen?** Task excerpts are off by default in 3D. Project labels, workspaces and agent states can still be visible. Quit the overlay if those details are sensitive.

## Legacy 2D

![The English Legacy classroom with one expanded project, a raised hand and a star.](docs/screenshots/classroom.png)

Prefer 2D, use macOS, or want to try another session source? Legacy supports **Orca** on both platforms and experimental **ThinkRail** and **T3 Code** connections. A raised hand means input is needed. A star signals an unread result.

<details>
<summary>Legacy setup, sources and appearance</summary>

On Windows, keep the DLLs and `data` folder next to the executable. Install the Microsoft Visual C++ x64 runtime if needed. On macOS, open the DMG and drag **AI 一小 Legacy** to Applications.

Select **Settings → Session source**. Only one source runs at a time. Expand a row to pick a member. Right-click a student to change their appearance or project uniform.

<img src="docs/screenshots/settings.png" width="34%" alt="Legacy settings and source selection"> <img src="docs/screenshots/appearance.png" width="53%" alt="Legacy appearance editor with pose preview">

| Source | Tested version | Setup and destination |
| --- | --- | --- |
| Orca | 1.4.232 | Start Orca with its CLI enabled. A click focuses the matching terminal. |
| [ThinkRail](https://github.com/JetBrains/thinkrail) · experimental | 0.5.0 | Start the local browser service on `localhost:24242`. A click opens the matching chat. |
| [T3 Code](https://github.com/pingdotgg/t3code) · experimental | 0.1.16 | Make the `t3` CLI available and choose one or more project folders in settings. A click opens the thread in the matching local environment or follows its official link. Pair the local browser first. |

A different major version blocks the connection. A different minor version shows a warning and lets you continue. Patch differences are accepted. If no students appear, check that the selected service is running, that it has an active session and that the attention filter is off. [Setup details and verification notes](docs/orchestrators.md).

</details>

## Development

| Project | Get started | Checks |
| --- | --- | --- |
| [3D · Windows](apps/desktop/README.md#从源码运行) | Godot 4.5.1, Python 3.11, Node.js and Vulkan | Run `python verify_classroom.py` in `apps/desktop` with the project environment active |
| [Legacy · Windows and macOS](apps/legacy/) | Flutter with Visual Studio C++ or Xcode. Run `flutter pub get --enforce-lockfile`, then `flutter run -d windows` or `flutter run -d macos` in `apps/legacy` | `dart analyze --fatal-infos` and `flutter test` |

[Record the demos](apps/desktop/README.md#readme) · [Character design](docs/appearance.md) · [Architecture](docs/technical-design.md) · [CI](.github/workflows/desktop.yml) · [Release process](docs/releasing-macos.md) · [Apache 2.0](LICENSE)

[Report a bug or suggest a feature](https://github.com/sanitor/ai_1st_pri/issues). Include the edition, OS, display scaling and session source. Remove private names, paths and conversations from screenshots.
