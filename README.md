# AI 1st Pri.

> An anime-style, human-like interaction tool for multi-coding-agent sessions that preserves flow state without consuming attention.

**AI 1st Pri.** is a desktop interface for working with multiple AI coding agents without constantly watching terminal windows. The Chinese name is **AI 一小**. “Pri.” is an abbreviation of “primary school.”

Each active coding-agent session is represented by a small student sitting behind a desk at the right edge of the screen. Different agents can have different characters, while animation communicates session state at a glance:

- **Idle** — the student daydreams or waits quietly.
- **Working** — the student writes, reads, or appears busy.
- **Waiting for the user** — the student raises a hand.
- **Completed** — the student presents the finished work and requests attention.
- **Failed or stopped** — the student shows a distinct error or departure state.
- **Hover** — a compact bubble summarizes the current task.
- **Click** — the shared terminal window opens the session’s full native TUI.

The goal is not to replace coding agents. AI 1st Pri. provides a calm, glanceable coordination layer over agents such as Oh My Pi, Claude Code, and Codex.

## Art Direction

The approved visual baseline is **Hand-drawn Colored Pencil Classroom Chibi**:

- high-resolution, non-pixel colored-pencil illustrations with mostly solid dark strokes, naturally ragged edges, uneven pencil pressure, rare long breaks at pencil lifts, muted warm colors, and no stippled white pinholes inside contours;
- large-headed, compact seated students at roughly 2–2.5 heads tall;
- one complete session unit per agent: student, chair, narrow school desk, and laptop;
- a near-orthographic elevated front view that keeps the face, desktop, laptop A-side, student legs, and desk legs readable;
- an upright laptop physically resting on the desk, with a large blank A-side information area;
- an equal-scale right-edge depth column where each front student may occlude the rear student's legs;
- viewer-left raised hands for states requiring attention.

Agent-specific clothing and accessories are intentionally deferred. The direction uses high-level chibi-JRPG drawing grammar without copying any existing character, costume, logo, UI, asset, palette, or composition. The single approved reference is [`art/style-baseline/classroom-overlay-final-reference.png`](art/style-baseline/classroom-overlay-final-reference.png); the full baseline is documented in [the technical design](docs/technical-design.md).

## Project Status

This repository currently contains architecture documentation and Windows-first feasibility spikes. It is not yet a production application.

The Windows experiments have validated the main architectural risks:

- transparent, borderless, always-on-top Flutter overlay;
- native hit regions with click-through transparent areas;
- Expanded and Compact overlay layouts;
- Windows ConPTY session ownership through `pty2`;
- real Oh My Pi TUI rendering through `xterm`;
- multiple live sessions sharing one switchable terminal window;
- terminal hiding and restoration without stopping child sessions;
- same-process Oh My Pi status events through an explicit extension sidechannel;
- `idle`, `working`, `waiting_user`, `completed`, `failed`, and `stopped` state mapping;
- clean process shutdown and non-zero-exit handling.

See [the technical design](docs/technical-design.md) for the product boundaries, architecture, validation matrix, known limitations, and OMP upgrade checklist.

## Architecture Direction

```mermaid
flowchart LR
    Overlay[Flutter desktop overlay\nstudents, desks, bubbles] --> SessionManager[Session Manager]
    Terminal[Shared Flutter terminal window] --> SessionManager
    SessionManager --> PTY[Cross-platform PTY layer]
    PTY --> Agent[AI coding agent TUI]
    Agent --> Adapter[Agent-specific status adapter]
    Adapter --> SessionManager
    SessionManager --> Overlay
```

The current Windows OMP path is:

```text
Flutter Desktop
  + Windows native overlay integration
  + pty2 / ConPTY
  + xterm
  + an OMP extension writing low-frequency JSONL status events
```

Terminal byte streams remain separate from low-frequency UI state. The character layer never parses or stores the full terminal output.

## Repository Layout

```text
art/
  style-baseline/                   Approved art references and layout concepts

docs/
  technical-design.md              Product and architecture decisions

experiments/
  flutter_overlay_spike/           Transparent overlay and hit-region validation
  flutter_terminal_spike/          ConPTY, xterm, OMP TUI, and status validation
```

## Running the Windows Spikes

Prerequisites:

- Windows 11
- Flutter Desktop with Windows support
- Visual Studio C++ desktop build tools
- Oh My Pi for the terminal and status experiments

### Overlay spike

```powershell
cd experiments/flutter_overlay_spike
flutter pub get
flutter run -d windows
```

### Terminal and OMP spike

```powershell
cd experiments/flutter_terminal_spike
flutter pub get
flutter run -d windows
```

The terminal spike was validated against OMP `17.1.8`. OMP is an external runtime dependency; review the upgrade checklist in the technical design before changing versions.

## Verification

Run each spike’s checks from its directory:

```powershell
flutter analyze
flutter test
```

The terminal suite covers PowerShell ConPTY, OMP startup and shutdown, VT screen behavior, same-process status events, managed-session state consumption, failure mapping, and multi-session switching.

## Next Milestone

Build the first end-to-end Windows vertical slice:

```text
launch OMP
→ show an idle student
→ submit a real temporary coding task
→ animate working
→ raise a hand for approval
→ complete the task
→ raise a hand for completion
→ click the student to restore the exact TUI
→ clear attention after the user reviews it
```

After that slice is stable, the next validation areas are mixed-DPI multi-monitor behavior, controlled provider failures, real built-in write approvals, long-running resource usage, packaging, signing, and recovery.

## Naming

- Official English name: **AI 1st Pri.**
- Official Chinese name: **AI 一小**
- Repository identifier: `ai_1st_pri`

## License

Licensed under the [Apache License 2.0](LICENSE).
