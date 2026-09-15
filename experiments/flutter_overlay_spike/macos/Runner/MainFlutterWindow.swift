import Cocoa
import FlutterMacOS

func overlayFlutterPoint(_ point: NSPoint, in bounds: NSRect) -> NSPoint {
  NSPoint(x: point.x, y: bounds.height - point.y)
}

func overlayAcceptsHit(_ point: NSPoint, in bounds: NSRect, regions: [NSRect]) -> Bool {
  regions.contains { $0.contains(overlayFlutterPoint(point, in: bounds)) }
}


class MainFlutterWindow: NSWindow {
  private let hitTestView = OverlayHitTestView()

  override func awakeFromNib() {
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
    overlayChannel.setMethodCallHandler { [weak self] call, result in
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
