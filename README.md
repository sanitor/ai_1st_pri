# AI 1st Pri. · AI 一小

English · [简体中文](README.zh-CN.md) · [Download macOS Alpha](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.1.0) · [Build from source](#build-from-source)

**See which coding agent needs you without switching windows.** AI 1st Pri. gives each project a row of students along the right edge of your main display. A raised hand means an agent needs input. Hover to read the question, then click to open that session.

![Paper Kite expanded across four desks. One student raises a hand to ask about the print edition, while Orchard and Pebble stay folded.](docs/screenshots/classroom.png)

*The current Flutter interface on an illustrated background. All projects, workspaces and messages in these images are fictional.*

## Choose a version

| | [v0.1.0 macOS Alpha](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.1.0) | Current source build |
| --- | --- | --- |
| Session source | Orca | Orca, ThinkRail or T3 Code |
| Interface | Simplified Chinese | System language, Simplified Chinese or English |
| Hover summaries | Always shown when available | Can be turned off |
| Student appearance | Project uniforms and individual looks | More styles, accessories and automatic first-time outfits |

**Installing the Alpha** · Start Orca with its CLI enabled. Download the universal DMG for Apple Silicon and Intel, open it and drag the app into Applications. The release includes a SHA-256 checksum. The Alpha uses an Apple Development certificate and is not notarized, so macOS may block launch.

[Windows x64 Alpha](https://github.com/sanitor/ai_1st_pri/releases/tag/windows-v0.2.0) includes the features below. Extract the full ZIP and run `ai_1st_school_overlay.exe`. This unsigned build requires the Visual C++ x64 runtime.

## Read the classroom

In the screenshot, **Paper Kite** has four agents across its workspaces. Two need attention. One has a question and another has finished work you haven't read yet.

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

## Build from source

On Windows install Visual Studio with Desktop development with C++ and Flutter 3.44.8. From the repository root run

```powershell
cd experiments/flutter_overlay_spike
flutter pub get --enforce-lockfile
flutter run -d windows
```


On macOS, install Xcode and Flutter with macOS desktop support. CI uses Flutter 3.44.3. Start your preferred orchestrator, then run these commands from the repository root.

```sh
cd experiments/flutter_overlay_spike
flutter pub get
flutter run -d macos
```

For development, run `dart analyze --fatal-infos` and `flutter test` in the same directory. Regenerate these images on macOS with `flutter test tool/readme_test.dart`. The [screenshot tool](experiments/flutter_overlay_spike/tool/readme_test.dart) renders only an isolated Flutter widget tree with sample data.

[Flutter project](experiments/flutter_overlay_spike/) · [Character design](docs/appearance.md) · [Technical design](docs/technical-design.md) · [Release checklist](docs/releasing-macos.md) · [Apache 2.0 license](LICENSE)
