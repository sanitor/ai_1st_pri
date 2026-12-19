# AI 1st Pri. Legacy · Flutter 2D desktop classroom

Run `flutter pub get` and `flutter run -d macos` with Orca running and its CLI on PATH. The app reads Orca directly. No browser or Node server is required.

The main display has one right-edge row per active project. Click a multi-agent row to fan out its students to the left. Use **收起** or click the project nameplate again to collapse it. Click an individual student to focus its terminal. Hover a student to see its workspace, provider, seat number and state in a temporary bubble with a local task or result excerpt. Completed agents rest once Orca marks their workspace as read. On macOS a confirmed switch also requests that the system reopen the Orca window. The gear menu includes an attention-only filter and a toggle for task summaries, and × closes the window. Only the current macOS path has been verified with this layout.

The toolbar and student column are centered vertically against the right edge of the primary display. The gear beside × opens Zoom. Drag the slider from 0.6× to 1.6× or use 重置 to restore 1.0×. Settings are stored locally and restored at startup, including Zoom, the attention-only filter and summary visibility. Turn off **悬停显示任务摘要** before screen sharing to hide task and result excerpts. Project and workspace names remain visible. Navigation errors appear separately for three seconds.

Open **学生外观** from the gear menu, or right-click a student to edit that seat directly. Use the arrows to switch projects and members. A project's shirt, pants and shoes apply across all workspaces. Each seat keeps its own hair and facial features. The two reset buttons work independently. Changes are previewed immediately and saved locally. On first load, each unconfigured project gets a random uniform. Each new pane inherits its project’s uniform and gets its own random appearance. Both are saved locally, including for hidden seats. Resetting either saves its original defaults. See the [appearance guide and pose previews](../../docs/appearance.md).

After changes to the M0 artwork or rig, run `node tool/export.cjs` with Google Chrome installed or CHROME pointing to a Chromium executable. This exports transparent layers, per-layer alpha spans and shared motion data into `assets/classroom`. Flutter composes each outfit at runtime. Run `flutter test` to check the workspace interaction and adapter.

The macOS app combines the current layers on a 36 × 54 grid per seat and sends the resulting hit rectangles to the native window. This leaves the transparent corners accessible to the underlying app. Hit testing is approximate near the outline.

## Earlier overlay spike

Validates the Flutter Desktop windowing, Orca adapter, and paper-doll requirements for the AI 1st Pri. character overlay. Windows and the macOS core path are verified; Linux, mixed-DPI multi-monitor setups, and additional desktop environments remain unverified.

## Verified

- transparent, borderless, always-on-top window docked to the right edge;
- Expanded and Compact modes;
- every attention-seeking student remains visible in Compact mode;
- compressed spacing for 15 students without scrolling;
- student clicks resolve to the correct session;
- a native non-rectangular Windows window region;
- clicks in transparent areas reach the underlying VS Code window;
- clicks inside student regions remain in Flutter.

`window_manager.setIgnoreMouseEvents(true, forward: true)` cannot provide partial interactivity on Windows. Its Windows implementation marks the whole window with `WS_EX_TRANSPARENT` but does not forward mouse movement back to Flutter. This spike instead sends Flutter interaction rectangles to the Windows runner through a MethodChannel and uses `SetWindowRgn` to clip the top-level window to their union.

On macOS, the runner uses a transparent non-opaque `NSWindow` and converts AppKit bottom-left hit coordinates to Flutter top-left coordinates before applying the same interactive rectangles. Native XCTest cases cover accepted student-region hits and transparent-region fall-through.

## Run

From this directory:

```powershell
$env:FLUTTER_STORAGE_BASE_URL = 'https://storage.flutter-io.cn'
$env:PUB_HOSTED_URL = 'https://pub.flutter-io.cn'
..\..\.tools\flutter\bin\flutter.bat run -d windows
```

Or use a Flutter installation available on `PATH`:

```powershell
flutter pub get
flutter run -d windows
```

## Verification

```text
flutter test --no-pub
flutter build macos --debug --no-pub
xcodebuild -project macos/Runner.xcodeproj -scheme Runner -configuration Debug -destination 'platform=macOS,arch=arm64' test
```

Flutter tests cover Expanded/Compact switching, student-to-session click mapping, paper-doll pose composition, Orca pane-handle joining, and stale-handle refresh. Native macOS tests cover coordinate conversion and transparent-region rejection. The built macOS app was launched successfully and published its native hit-test regions.
