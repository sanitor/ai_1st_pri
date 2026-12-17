import Cocoa
import FlutterMacOS

func overlayFlutterPoint(_ point: NSPoint, in bounds: NSRect) -> NSPoint {
  NSPoint(x: point.x, y: bounds.height - point.y)
}

// Mouse tracking and AppKit hit testing share the same geometry. A stationary
// pointer can cross a moving hand, so invalidate on every new set of regions.
struct OverlayHitRegions {
  var rectangles: [NSRect] = [] {
    didSet { lastPoint = nil }
  }
  private var lastPoint: NSPoint?
  private var lastHit = false

  mutating func contains(_ point: NSPoint, in bounds: NSRect) -> Bool {
    let target = overlayFlutterPoint(point, in: bounds)
    if target != lastPoint {
      lastPoint = target
      lastHit = rectangles.contains { $0.contains(target) }
    }
    return lastHit
  }
}


// A successful CLI receipt identifies the pane, but a minimized window
// may still be in the Dock. Send a reopen event to the running app.
func revealRunningApplication(_ bundleID: String, completion: @escaping (Bool) -> Void) {
  guard let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first,
        let url = running.bundleURL else { completion(false); return }
  let config = NSWorkspace.OpenConfiguration()
  config.activates = true
  config.createsNewApplicationInstance = false
  NSWorkspace.shared.openApplication(at: url, configuration: config) { app, _ in
    DispatchQueue.main.async {
      guard let app, app.processIdentifier == running.processIdentifier else {
        completion(false)
        return
      }
      if app.isHidden { app.unhide() }
      let pid = app.processIdentifier
      func visible() -> Bool {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                 kCGNullWindowID) as? [[String: Any]]
        return windows?.contains { window in
          window[kCGWindowOwnerPID as String] as? pid_t == pid &&
          window[kCGWindowLayer as String] as? Int == 0
        } == true
      }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
        if visible() { completion(true); return }
        // Only use existing accessibility permission. Never prompt on a click.
        if AXIsProcessTrusted() {
          let target = AXUIElementCreateApplication(pid)
          var windows: CFTypeRef?
          AXUIElementCopyAttributeValue(target, kAXWindowsAttribute as CFString, &windows)
          for window in windows as? [AXUIElement] ?? [] {
            var minimized: CFTypeRef?
            AXUIElementCopyAttributeValue(window, kAXMinimizedAttribute as CFString, &minimized)
            if minimized as? Bool == true {
              AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
              AXUIElementPerformAction(window, kAXRaiseAction as CFString)
              break
            }
          }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) { completion(visible()) }
      }
    }
  }
}

func classroomFrame(in visible: NSRect) -> NSRect {
  let width = min(visible.width, 810)
  return NSRect(x: visible.maxX - width, y: visible.minY, width: width, height: visible.height)
}

class MainFlutterWindow: NSWindow {
  private let hitTestView = OverlayHitTestView()

  private var tracking: Timer?
  private var channel: FlutterMethodChannel?

  @objc private func dockPrimary() {
    guard let bounds = NSScreen.screens.first?.visibleFrame else { return }
    setFrame(classroomFrame(in: bounds), display: true)
  }

  private func beginTracking() {
    dockPrimary()
    guard tracking == nil else { return }
    NotificationCenter.default.addObserver(self, selector: #selector(dockPrimary),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    let workspace = NSWorkspace.shared.notificationCenter
    workspace.addObserver(self, selector: #selector(willSleep),
      name: NSWorkspace.willSleepNotification, object: nil)
    workspace.addObserver(self, selector: #selector(didWake),
      name: NSWorkspace.didWakeNotification, object: nil)
    startPointerTracking()
  }

  @objc private func willSleep() {
    tracking?.invalidate()
    tracking = nil
    channel?.invokeMethod("systemSleep", arguments: nil)
  }

  @objc private func didWake() {
    dockPrimary()
    startPointerTracking()
    channel?.invokeMethod("systemWake", arguments: nil)
  }

  private func startPointerTracking() {
    guard tracking == nil else { return }
    tracking = Timer.scheduledTimer(withTimeInterval: 1/60, repeats: true) { [weak self] _ in
      guard let self, NSEvent.pressedMouseButtons == 0 else { return }
      let hit = self.hitTestView.accepts(self.mouseLocationOutsideOfEventStream)
      if self.ignoresMouseEvents == hit {
        self.ignoresMouseEvents = !hit
        if !hit { self.channel?.invokeMethod("pointerOutside", arguments: nil) }
      }
    }
  }

  override func awakeFromNib() {
    let prefs = UserDefaults.standard
    if !prefs.bool(forKey: "migratedPrototypeSettings") {
      let prototype = prefs.persistentDomain(forName: "com.example.ai1stSchoolOverlay")
      for key in ["classroomZoom", "classroomAttentionOnly", "classroomWardrobe.v1"] {
        if prefs.object(forKey: key) == nil, let value = prototype?[key] {
          prefs.set(value, forKey: key)
        }
      }
      prefs.set(true, forKey: "migratedPrototypeSettings")
    }
    let flutterViewController = FlutterViewController()
    flutterViewController.backgroundColor = .clear
    flutterViewController.mouseTrackingMode = .always

    backgroundColor = .clear
    isOpaque = false
    hasShadow = false
    level = .floating
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

    let windowFrame = frame
    let hostViewController = NSViewController()
    hostViewController.addChild(flutterViewController)
    hitTestView.addSubview(flutterViewController.view)
    flutterViewController.view.frame = hitTestView.bounds
    flutterViewController.view.autoresizingMask = [.width, .height]
    hostViewController.view = hitTestView
    contentViewController = hostViewController
    setFrame(windowFrame, display: true)

    let overlayChannel = FlutterMethodChannel(
      name: "ai1st/overlay",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    channel = overlayChannel
    overlayChannel.setMethodCallHandler { [weak self] call, result in
      if call.method == "chooseProjectFolders" {
        let picker = NSOpenPanel()
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.allowsMultipleSelection = true
        NSApp.activate(ignoringOtherApps: true)
        picker.begin { response in
          result(response == .OK ? picker.urls.map { $0.path } : nil)
        }
        return
      }
      if call.method == "revealOrca" {
        revealRunningApplication("com.stablyai.orca") { visible in
          if visible { result(nil) }
          else { result(FlutterError(code: "orca_hidden", message: "Orca window unavailable", details: nil)) }
        }
        return
      }
      if call.method == "dockPrimary" {
        self?.beginTracking()
        result(nil)
        return
      }
      guard call.method == "setInteractiveRegions" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let rawRegions = call.arguments as? [[String: NSNumber]] else {
        result(FlutterError(
          code: "invalid_regions",
          message: "Expected a list of rectangles.",
          details: nil
        ))
        return
      }

      let regions = rawRegions.compactMap { region -> NSRect? in
        guard
          let x = region["x"]?.doubleValue,
          let y = region["y"]?.doubleValue,
          let width = region["width"]?.doubleValue,
          let height = region["height"]?.doubleValue,
          width > 0,
          height > 0
        else {
          return nil
        }
        return NSRect(x: x, y: y, width: width, height: height)
      }
      self?.hitTestView.regions.rectangles = regions
      result(regions.count)
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }

}

private final class OverlayHitTestView: NSView {
  var regions = OverlayHitRegions()

  func accepts(_ point: NSPoint) -> Bool {
    regions.contains(point, in: bounds)
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    guard accepts(point) else {
      return nil
    }
    return super.hitTest(point) ?? self
  }
}
