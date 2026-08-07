# Flutter Overlay Spike

Validates the Flutter Desktop windowing and layout requirements for the AI 1st Pri. character overlay. The current spike covers Windows only; macOS, Linux, mixed-DPI multi-monitor setups, and additional desktop environments remain unverified.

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

```powershell
flutter analyze
flutter test
```

Widget tests cover 15 simultaneous attention students, Expanded/Compact switching, and student-to-session click mapping.
