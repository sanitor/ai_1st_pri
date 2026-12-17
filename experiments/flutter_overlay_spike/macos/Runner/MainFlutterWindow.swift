import Cocoa
import FlutterMacOS

func overlayFlutterPoint(_ point: NSPoint, in bounds: NSRect) -> NSPoint {
  NSPoint(x: point.x, y: bounds.height - point.y)
}

func overlayAcceptsHit(_ point: NSPoint, in bounds: NSRect, regions: [NSRect]) -> Bool {
  regions.contains { $0.contains(overlayFlutterPoint(point, in: bounds)) }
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

class MainFlutterWindow: NSWindow {
  private let hitTestView = OverlayHitTestView()

  private var tracking: Timer?
  private var channel: FlutterMethodChannel?

  @objc private func dockPrimary() {
    guard let bounds = NSScreen.screens.first?.visibleFrame else { return }
    let width = min(bounds.width, 810)
    setFrame(NSRect(x: bounds.maxX - width, y: bounds.minY, width: width,
                    height: bounds.height), display: true)
  }

  private func beginTracking() {
    dockPrimary()
    NotificationCenter.default.addObserver(self, selector: #selector(dockPrimary),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    tracking = Timer.scheduledTimer(withTimeInterval: 1/60, repeats: true) { [weak self] _ in
      guard let self, NSEvent.pressedMouseButtons == 0 else { return }
      let hit = overlayAcceptsHit(self.mouseLocationOutsideOfEventStream,
        in: self.hitTestView.bounds, regions: self.hitTestView.interactiveRegions)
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
      self?.hitTestView.interactiveRegions = regions
      result(regions.count)
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }

}

private final class OverlayHitTestView: NSView {
  var interactiveRegions: [NSRect] = []

  override func hitTest(_ point: NSPoint) -> NSView? {
    guard overlayAcceptsHit(point, in: bounds, regions: interactiveRegions) else {
      return nil
    }
    return super.hitTest(point) ?? self
  }
}
