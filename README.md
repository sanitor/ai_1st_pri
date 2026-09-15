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
- **Click** — Orca opens and focuses the session’s exact native terminal pane.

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

This repository contains the companion-overlay design, art production inputs, and feasibility spikes. It is not yet a production application.

The architecture now uses [Orca](https://github.com/stablyai/orca) as the complete agent/worktree/terminal backend. AI 1st Pri. is a low-attention transparent companion overlay: it reads Orca's structured worktree and agent state, renders each session as a student, and focuses the exact Orca terminal when that student is clicked.

Validated risks include:

- transparent, borderless, always-on-top Flutter overlay on Windows and macOS;
- native hit regions with click-through transparent areas on Windows and macOS;
- Expanded and Compact overlay layouts;
- paper-doll composition mechanics in Flutter; current art layers are unapproved spike assets;
- Windows PTY/TUI/session experiments retained as historical evidence;
- Orca CLI coverage for worktree/agent snapshots, terminal discovery, exact terminal focus, multi-agent orchestration, and OMP/Claude/Codex/Pi support.
- a real Orca 1.4.180 macOS loop from structured OMP state to a rendered student and back to the exact Orca terminal pane on click.

The project no longer plans to ship its own PTY, terminal renderer, Session Manager, or per-agent status adapters. See [the technical design](docs/technical-design.md) for the Orca adapter contract, state mapping, validation evidence, known upstream risk, and vertical-slice acceptance criteria.

## Architecture Direction

```mermaid
flowchart LR
    Overlay[AI 1st Pri. Flutter overlay\nstudents, desks, bubbles] -->|worktree/agent snapshots| CLI[Orca CLI]
    CLI --> Runtime[Orca desktop runtime]
    Runtime --> Agents[Agents, hooks, orchestration]
    Runtime --> PTY[PTY, terminals, restore]
    Runtime --> UI[Orca desktop UI]
    Overlay -->|focus terminal handle| CLI
    CLI --> UI
```

The intended runtime path is:

```text
AI 1st Pri. transparent companion overlay
  → orca worktree ps --json
  → orca terminal list --json
  → render agent states as students
  → click student
  → orca terminal switch --terminal <handle>
  → Orca opens the exact worktree/tab/pane
```

Orca remains the source of truth. The character layer never parses or stores terminal byte streams.

## Repository Layout

```text
art/
  style-baseline/                   Approved visual reference with two students
  rigging/student-pose-candidates/  Blue/olive AI pose candidates and review manifest
  rigging/student-pose-skins/       Unapproved transparent full-pose spike skins
  rigging/student-olive-production/ Rejected legacy candidate; marked NOT_APPROVED
  rigging/build_pose_skins.py       Candidate full-pose skin builder
  rigging/build_paper_doll.py       Validator for approved atomic RGBA layers
  rigging/student-olive/            Source-faithful olive visible-layer reference

docs/
  technical-design.md              Orca-backed product and architecture decisions

experiments/
  flutter_overlay_spike/           Windows/macOS transparent overlay validation
  flutter_terminal_spike/          Retained Windows historical PTY/TUI evidence
```

## Running the Overlay Spike

Prerequisites:

- Flutter Desktop;
- Windows 11 or macOS.

```text
cd experiments/flutter_overlay_spike
flutter pub get
flutter run -d windows   # Windows
flutter run -d macos     # macOS
```

The terminal spike is historical validation only; production direction uses Orca's terminal/runtime.

## Verification

Run the overlay checks from its directory:

```text
flutter test
flutter build macos --debug   # macOS smoke build
```

The six Flutter tests cover Expanded/Compact layout, student-to-session click mapping, raised-arm composition, Orca pane-handle joining, and stale-handle refresh. Two native macOS XCTest cases defend AppKit-to-Flutter hit-coordinate conversion and transparent-region fall-through. The macOS app has also been smoke-built and launched with a transparent, borderless, floating window and native interactive-region publication.

The current paper-doll art is not production-approved. The baseline contains two distinct students—blue raised-hand and olive writing—not one skin with two actions. AI-generated full-pose candidates and transparent spike skins are retained for review only; the earlier box-crop output remains marked `NOT_APPROVED`.

## Next Milestone

Build the first Orca-backed vertical slice:

```text
launch Claude, Codex, and OMP sessions in Orca
→ discover worktrees, agents, and terminal panes through Orca CLI JSON
→ render one student per agent
→ animate working / waiting / done
→ click any student
→ bring Orca forward at the exact worktree, tab, and pane
→ survive an Orca restart without reusing stale terminal handles
```

After that slice is stable, validate mixed-DPI multi-monitor behavior, Linux X11/Wayland, lower-latency Orca status streaming, long-running resource usage, packaging, signing, and final human art approval across all poses.

## Naming

- Official English name: **AI 1st Pri.**
- Official Chinese name: **AI 一小**
- Repository identifier: `ai_1st_pri`

## License

Licensed under the [Apache License 2.0](LICENSE).
