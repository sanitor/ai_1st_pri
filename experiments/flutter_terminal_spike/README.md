# Windows Terminal and OMP Spike

Validates multiple Oh My Pi sessions hosted in Windows ConPTY and displayed through one switchable Flutter terminal workspace.

## Run

```powershell
flutter pub get
flutter run -d windows
```

Run the test matrix with:

```powershell
flutter test
```

The window starts two independent OMP sessions by default. `OMP Session A` and `OMP Session B` switch the active `TerminalView`, while the toolbar displays the current state reported through the same-process extension sidechannel.

## Scope

- PTY: `pty2` 0.5.3 using Windows ConPTY.
- Terminal renderer: `xterm` 4.0.0.
- Verified: PowerShell UTF-8, ANSI, resize, bidirectional I/O, and exit codes; OMP 17.1.8 TUI rendering, actual VT/synchronized-screen behavior, resize, `/quit`, two-session switching, window hide/restore, and clean process shutdown.
- Same-process status: `omp-status-extension.ts` listens to OMP lifecycle, tool, and approval events and writes per-session JSONL records consumed by Flutter. Tests cover `idle`, `working`, `waiting_user`, `completed`, `failed`, and `stopped`.
- Headless protocols: OMP `--mode=json` and ACP v1 are verified, but both create independent agent sessions and are not used as TUI sidecars.
- OMP 17.1.8 behavior: `--no-extensions` suppresses the explicit `--extension` in this environment, so the status configuration loads `omp-status-extension.ts` without passing `--no-extensions`.
- Not yet covered: a real file-modifying coding task in the interactive TUI, controlled provider failures, real built-in write approval, macOS/Linux PTYs, and the production Compact Mode-to-terminal lifecycle.
