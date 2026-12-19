# AI 1st Pri. · AI 一小

English · [简体中文](README.zh-CN.md)

**When a coding agent needs you, it raises its hand.**

AI 1st Pri. turns the right edge of your desktop into a tiny classroom. Each student represents a coding agent, and each row belongs to a project. Keep writing code while they work. When a hand goes up, hover to read the question and click the student to return to the session.

## Choose an edition

| Edition | Platform | Getting started |
| --- | --- | --- |
| [3D · Godot](apps/desktop/) | Windows x64 | Animated classmates, a portrait editor and one column of Orca projects. Extract the entire 3D ZIP and run `AI-1st-Pri.exe`. |
| [Legacy · 2D Flutter](apps/legacy/) | Windows x64 and universal macOS | Keeps the paper dolls, existing preferences and orchestrator options. Run `ai_1st_school_overlay.exe` on Windows or open the Legacy DMG on macOS. |

See [Releases](https://github.com/sanitor/ai_1st_pri/releases) for available builds. 3D requires Vulkan and the Orca CLI on PATH. The ZIP includes Godot and Node. [Preview](apps/desktop/portrait-class.png) · [Run from source](apps/desktop/README.md#从源码运行) · [Release process](docs/releasing-macos.md)

## Legacy 2D

The downloads and instructions below cover the existing 2D releases.

**[Download Windows x64 · v0.2.0 ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/windows-v0.2.0/AI-1st-Pri-v0.2.0-Windows-x64.zip)** · **[Download macOS · v0.1.0 DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.1.0/AI-1st-Pri-v0.1.0-macOS-universal.dmg)** · [Setup](#get-started)

![Paper Kite expanded across four desks. One student raises a hand while another holds up a star. Orchard and Pebble stay folded.](docs/screenshots/classroom.png)

*In Paper Kite, one agent is waiting for a decision and another has a result ready to review. The app UI is shown with fictional sessions on an illustrated desktop.*

## Get started

Both downloads are Alpha builds. You’ll need a running session in a supported app. **Orca** works with both releases. Windows v0.2.0 also supports **ThinkRail** and **T3 Code** experimentally.

| Platform | Install | Release notes and SHA-256 |
| --- | --- | --- |
| Windows x64 | [Download the ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/windows-v0.2.0/AI-1st-Pri-v0.2.0-Windows-x64.zip), extract the entire folder and run `ai_1st_school_overlay.exe`. Keep the DLLs and `data` folder beside it. | [v0.2.0](https://github.com/sanitor/ai_1st_pri/releases/tag/windows-v0.2.0) |
| macOS · Apple Silicon and Intel | [Open the universal DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.1.0/AI-1st-Pri-v0.1.0-macOS-universal.dmg) and drag **AI 一小** into Applications. | [v0.1.0](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.1.0) |

The Windows build is unsigned and requires the Microsoft Visual C++ x64 runtime. The macOS build uses an Apple Development certificate and hasn’t been notarized. Your OS may show a warning or block launch.

1. **Start a session.** Open Orca with its CLI enabled and start a coding agent. For another source, follow the [connection guide](#connect-an-orchestrator).
2. **Launch AI 1st Pri.** Look for a student on the right edge of your main display. Hover over a student to see what they’re working on.
3. **Return to the right session.** Click a student to jump back. If a project has several agents, click its nameplate to expand the row first.

The guide below covers **Windows v0.2.0 and the current source build**. The macOS v0.1.0 download is in Simplified Chinese, connects to Orca only and always shows available summaries. Build [from source](#build-from-source) on Mac for English, additional session sources, the summary toggle and expanded appearance options.

## Read the classroom

| Student | Session state |
| --- | --- |
| Writing | Working |
| Hand raised | Waiting for input or approval |
| Holding up a star | Finished with an unread result |
| Resting on one hand | Idle, finished and seen, or finished without read information |
| Head down on the desk | Interrupted or failed |
| Faded | Disconnected or showing the last snapshot while offline |

- **Expand a project** by clicking its student or desk nameplate. Other students appear to the left. Click **Fold** or the nameplate to close the row.
- **Open a session** by clicking a student in an expanded row. Single-agent projects open directly. With Orca, the app also tries to bring a minimized window back.
- **Hover** for the workspace, provider, state and a local excerpt of the task or reply, when available. Orca reports read status per workspace, so completed students in one workspace share it.
- **Find the next request** with **Needs attention only**. It keeps projects with pending input, unread results or interruptions. Page controls highlight activity outside the current view.

The column stays vertically centered. Clicks in transparent areas pass through to the app underneath.

## Make the classroom yours

<p>
  <img src="docs/screenshots/settings.png" width="34%" alt="Settings with zoom, attention filter, task summaries, session source and language">
  <img src="docs/screenshots/appearance.png" width="53%" alt="Student appearance editor with a live preview and hairstyle, color and face options">
</p>

Open the **gear** to adjust zoom from **0.6× to 1.6×**, change language or select a session source. Settings are saved locally and restored at launch.

**Right-click a student** to edit that seat, or go to **Settings → Student appearance**. Choose a shared shirt, pants and shoes for the project. Give each agent its own hair, eyes, brows, mouth, cheeks and glasses. Preview six poses without changing the task. Personal looks and uniforms have separate reset buttons.

New projects and students get a random look once. The app remembers it across restarts and keeps each orchestrator's choices separate. [Explore the artwork and poses](docs/appearance-preview.png).

> **Before sharing your screen**, turn off **Show task summaries** to hide task and reply excerpts. Desk labels, workspace names and agent states can still be visible. Quit with **×** if those are sensitive too. The v0.1.0 Alpha has no summary toggle.

## Connect an orchestrator

Select **Settings → Session source**. Only one source is active at a time. Switching stops the previous connection and clears its students. On launch the app retries the last selection, defaulting to Orca on first use.

| Source | Tested version | Setup and destination |
| --- | --- | --- |
| Orca | 1.4.232 | Start Orca with its CLI enabled. A click focuses the matching terminal. |
| [ThinkRail](https://github.com/JetBrains/thinkrail) · experimental | 0.5.0 | Start the local browser service on `localhost:24242`. A click opens the matching chat. |
| [T3 Code](https://github.com/pingdotgg/t3code) · experimental | 0.1.16 | Make the `t3` CLI available and choose one or more project folders in settings. A click opens the thread in the matching local environment or follows its official link. Pair the local browser first. |

A different major version blocks the connection. A different minor version shows a warning and lets you continue. Patch differences are accepted. If no students appear, check that the selected service is running, that it has an active session and that the attention filter is off. [Setup details and verification notes](docs/orchestrators.md).

## Share feedback

[Open an issue](https://github.com/sanitor/ai_1st_pri/issues) with a use case, suggestion or bug report. For display issues, include your OS, app version, session source, display scaling and steps to reproduce. Hide project names, paths and conversations before sharing screenshots.

## Build from source

On Windows install Visual Studio with Desktop development with C++ and Flutter 3.44.8. From the repository root run

```powershell
cd apps/legacy
flutter pub get --enforce-lockfile
flutter run -d windows
```

On macOS, install Xcode and Flutter with macOS desktop support. CI uses Flutter 3.44.3. Start your preferred orchestrator, then run these commands from the repository root.

```sh
cd apps/legacy
flutter pub get --enforce-lockfile
flutter run -d macos
```

For development, run `dart analyze --fatal-infos` and `flutter test` in the same directory. Regenerate these images on macOS with `flutter test tool/readme_test.dart`. The [screenshot tool](apps/legacy/tool/readme_test.dart) renders only an isolated Flutter widget tree with sample data.

[Flutter project](apps/legacy/) · [Character design](docs/appearance.md) · [Technical design](docs/technical-design.md) · [Godot 3D experiments](experiments/godot_m7/README.md) · [Desktop CI/CD](.github/workflows/desktop.yml) · [Release checklist](docs/releasing-macos.md) · [Apache 2.0 license](LICENSE)
