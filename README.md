# AI 1st Pri. · AI 一小

English · [简体中文](README.zh-CN.md)

**When a coding agent needs you, it raises its hand.**

AI 1st Pri. turns the right edge of your desktop into a tiny classroom. Each student represents a coding agent, and each row belongs to a project. Keep writing code while they work. When a hand goes up, hover to read the question and click the student to return to the session.

## Choose an edition · v0.3.0 Alpha

| Edition | Platform | Download | Launch |
| --- | --- | --- | --- |
| [3D · Godot](apps/desktop/) | Windows x64 | [3D ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.3.0/AI-1st-Pri-3D-v0.3.0-Windows-x64.zip) | `AI-1st-Pri.exe` |
| [Legacy · 2D](apps/legacy/) | Windows x64 | [Legacy ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/v0.3.0/AI-1st-Pri-Legacy-v0.3.0-Windows-x64.zip) | `ai_1st_school_overlay.exe` |
| [Legacy · 2D](apps/legacy/) | macOS · Apple Silicon & Intel | [Legacy DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.3.0/AI-1st-Pri-Legacy-v0.3.0-macOS-universal.dmg) | AI 一小 Legacy |

[Release notes and SHA-256 checksums](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.3.0) · [Earlier releases](https://github.com/sanitor/ai_1st_pri/releases) · [Release process](docs/releasing-macos.md)

**3D** requires a Vulkan-capable GPU and the Orca CLI on PATH. Extract the whole ZIP, including the `runtime` folder. Godot and Node.js are bundled. Right-click a student to edit their appearance, or Ctrl + right-click to quit. Run `AI-1st-Pri.exe --demo` to try it offline. [Run from source](apps/desktop/README.md#从源码运行)

![The 3D classroom and student appearances](apps/desktop/portrait-class.png)

<details>
<summary>Previous downloads</summary>

**[Download Windows x64 · v0.2.0 ZIP](https://github.com/sanitor/ai_1st_pri/releases/download/windows-v0.2.0/AI-1st-Pri-v0.2.0-Windows-x64.zip)** · **[Download macOS · v0.1.0 DMG](https://github.com/sanitor/ai_1st_pri/releases/download/v0.1.0/AI-1st-Pri-v0.1.0-macOS-universal.dmg)**

</details>

## Legacy 2D

The following guide covers the Legacy edition. [Get started](#get-started)

![Paper Kite expanded across four desks. One student raises a hand while another holds up a star. Orchard and Pebble stay folded.](docs/screenshots/classroom.png)

*In Paper Kite, one agent is waiting for a decision and another has a result ready to review. The app UI is shown with fictional sessions on an illustrated desktop.*

## Get started

Legacy supports **Orca** on both platforms, with experimental **ThinkRail** and **T3 Code** adapters.

- On Windows x64, extract the entire ZIP and run `ai_1st_school_overlay.exe`. Keep the DLLs and `data` folder beside it. Requires the Microsoft Visual C++ x64 runtime.
- On macOS, open the universal DMG and drag **AI 一小 Legacy** into Applications.

Both Windows builds are unsigned. The macOS build has an ad hoc signature without verified developer identity or Apple notarization. Your OS may warn or block launch.

1. **Start a session.** Open Orca with its CLI enabled and start a coding agent. For another source, follow the [connection guide](#connect-an-orchestrator).
2. **Launch AI 1st Pri.** Look for a student on the right edge of your main display. Hover over a student to see what they’re working on.
3. **Return to the right session.** Click a student to jump back. If a project has several agents, click its nameplate to expand the row first.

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

> **Before sharing your screen**, turn off **Show task summaries** to hide task and reply excerpts. Desk labels, workspace names and agent states can still be visible. Quit with **×** if those are sensitive too.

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
