# Flutter Overlay Spike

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
