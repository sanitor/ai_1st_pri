# AI 1st Pri.

> An anime-style, human-like interaction tool for multi-coding-agent sessions that preserves flow state without consuming attention.

**AI 1st Pri.** is a desktop interface for working with multiple AI coding agents without constantly watching terminal windows. The Chinese name is **AI 一小**. “Pri.” is an abbreviation of “primary school.”

The [Flutter 2D desktop app](experiments/flutter_overlay_spike/) places one row per active project along the right edge of the primary display. A student writes while working, raises a hand for input, shows unread work and rests after it has been seen, or lowers their head after an interruption. The attention filter keeps rows that need a response.

A nameplate on the rightmost desk shows the project name. Hover a student for workspace details and a local excerpt of the task or result. Click a multi-agent row to reveal students from all its workspaces to the left. Click a student to open the corresponding session, or use **收起** or the nameplate to collapse the row. Single-agent rows focus directly.

## Architecture

The source build uses one orchestrator at a time. Select Orca (default), ThinkRail or T3 Code in settings. The latter two integrations are experimental. See [setup and verification](docs/orchestrators.md). The app remembers the selection and keeps each source’s student appearances separate. Settings also let you follow the system language or choose Simplified Chinese or English. Godot is deferred until the 3D phase. See the [current technical design](docs/technical-design.md) and [archived 3D proposal](docs/godot-3d-proposal.md).

## Art and prototypes

- [Student customization](docs/appearance.md) and [pose previews](docs/appearance-preview.png)
- [Classroom composition reference](art/style-baseline/classroom-overlay-final-reference.png)
- [Shared paper-doll motion](experiments/m0/doll/) and [head variants](experiments/m0/heads/)
- [Browser classroom for comparison](experiments/orca_live/)
- [Flutter app, atlas exporter and tests](experiments/flutter_overlay_spike/)

## macOS Alpha

[Download v0.1.0](https://github.com/sanitor/ai_1st_pri/releases/tag/v0.1.0) for Apple Silicon and Intel. Start Orca first. The DMG uses an Apple Development certificate and has not been notarized. macOS may block launch. Source build instructions follow. See the [release checklist](docs/releasing-macos.md).

In the current source build, turn off **悬停显示任务摘要** in settings to hide task and reply excerpts while sharing your screen. Project and workspace names remain visible. The v0.1.0 Alpha always shows excerpts on hover. The app processes them locally.

## Run and verify on macOS

Start Orca and make sure its CLI and Flutter are on PATH.

```sh
cd experiments/flutter_overlay_spike
flutter pub get
flutter test
flutter run -d macos
```

The current desktop layout is under active development. Windows and mixed-DPI behavior still need verification with this layout.

## Naming

- Official English name: **AI 1st Pri.**
- Official Chinese name: **AI 一小**
- Repository identifier: `ai_1st_pri`

## License

Licensed under the [Apache License 2.0](LICENSE).
