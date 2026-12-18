// Compile and run with audit_macos.sh. Use a separate native window as a click sink.
import Cocoa

final class Sink: NSView {
  var downs = 0
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func mouseDown(with event: NSEvent) { downs += 1 }
  override func draw(_ dirtyRect: NSRect) {
    NSColor(white: 0.28, alpha: 1).setFill()
    bounds.fill()
  }
}
struct Snapshot: Decodable {
  var pos: [Int]
  var size: [Int]
  var scale: Double
  var alpha: Bool
}
enum Failure: Error { case invalid(String) }
func require(_ condition: Bool, _ message: String) throws {
  if !condition { throw Failure.invalid(message) }
}
func spin(_ seconds: Double) {
  let until = Date().addingTimeInterval(seconds)
  while Date() < until {
    if let event = NSApp.nextEvent(matching: .any, until: until, inMode: .default, dequeue: true) {
      NSApp.sendEvent(event)
    }
  }
}
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let pid = pid_t(CommandLine.arguments[2])!
let tracking = CommandLine.arguments.contains("--tracking")
let clicks = CommandLine.arguments.contains("--clicks")
let screen = NSScreen.screens[0]
let frame = screen.visibleFrame
let height = screen.frame.height
let panel = NSPanel(
  contentRect: NSRect(x: frame.minX + 155, y: frame.midY - 275, width: 280, height: 550),
  styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
let sink = Sink()
panel.contentView = sink
panel.hasShadow = false
panel.hidesOnDeactivate = false
panel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue - 1)
func windows() -> [[String: Any]] {
  (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
    as? [[String: Any]]) ?? []
}
func rect(_ window: [String: Any]) -> CGRect {
  if let bounds = window[kCGWindowBounds as String] as? NSDictionary {
    return CGRect(dictionaryRepresentation: bounds) ?? .zero
  }
  return .zero
}
func hitCount() -> Int {
  let log =
    (try? String(contentsOf: dir.appendingPathComponent("engine.log"), encoding: .utf8)) ?? ""
  return log.components(separatedBy: "M7 HIT ").count - 1
}
func checkTracking(_ box: CGRect, _ overlayID: Int) throws {
  let start = NSEvent.mouseLocation
  let point = CGPoint(x: box.minX + 48, y: box.minY + 76)
  let target = CGPoint(x: point.x, y: height - point.y)
  func stationary() -> Bool {
    let mouse = NSEvent.mouseLocation
    return hypot(mouse.x - target.x, mouse.y - target.y) < 2 && NSEvent.pressedMouseButtons == 0
  }
  try require(
    panel.frame.contains(target) && NSEvent.pressedMouseButtons == 0,
    "pointer in use or outside sink")
  CGWarpMouseCursorPosition(point)
  defer {
    if stationary() { CGWarpMouseCursorPosition(CGPoint(x: start.x, y: height - start.y)) }
  }
  for (signal, expected) in [
    ("", overlayID), ("move-hand", panel.windowNumber), ("return-hand", overlayID),
  ] {
    if !signal.isEmpty { try Data().write(to: dir.appendingPathComponent(signal)) }
    spin(0.2)
    try require(stationary(), "pointer moved")
    try require(
      NSWindow.windowNumber(at: target, belowWindowWithWindowNumber: 0) == expected,
      "wrong stationary recipient")
  }
  print("stationary pointer: Godot -> sink -> Godot")
}
func checkClicks(_ overlay: CGRect) throws {
  try require(CGPreflightPostEventAccess(), "no event permission")
  let start = NSEvent.mouseLocation
  var last = start
  defer {
    if hypot(NSEvent.mouseLocation.x - last.x, NSEvent.mouseLocation.y - last.y) < 2 {
      CGWarpMouseCursorPosition(CGPoint(x: start.x, y: height - start.y))
    }
  }
  for (x, y, solid) in [
    (100, 42, true), (100, 131, false), (50, 131, true), (100, 172, false),
    (100, 222, true), (20, 50, false), (100, 280, true), (48, 76, true),
  ] {
    let point = CGPoint(
      x: overlay.minX + CGFloat(x) * overlay.width / 160,
      y: overlay.minY + CGFloat(y) * overlay.height / 360)
    let appPoint = CGPoint(x: point.x, y: height - point.y)
    try require(panel.frame.contains(appPoint) && panel.isVisible, "outside test sink")
    try require(
      hypot(NSEvent.mouseLocation.x - last.x, NSEvent.mouseLocation.y - last.y) < 2,
      "pointer in use")
    CGWarpMouseCursorPosition(point)
    last = appPoint
    spin(0.19)
    let mouse = NSEvent.mouseLocation
    try require(
      hypot(mouse.x - appPoint.x, mouse.y - appPoint.y) < 2 && NSEvent.pressedMouseButtons == 0,
      "pointer in use")
    // The Dock can own a full-screen layer at mainMenu level. Check the
    // actual event recipient via AppKit below as well as both test windows.
    let stack = windows().filter {
      rect($0).contains(point)
        && ($0[kCGWindowLayer as String] as? Int ?? 0) <= NSWindow.Level.floating.rawValue
    }
    let owners = stack.compactMap { $0[kCGWindowOwnerPID as String] as? Int32 }
    let me = ProcessInfo.processInfo.processIdentifier
    try require(owners.prefix(2).elementsEqual([pid, me]), "unexpected window at test point")
    let destination = NSWindow.windowNumber(at: appPoint, belowWindowWithWindowNumber: 0)
    let overlayID = stack[0][kCGWindowNumber as String] as? Int
    print("routing", destination, panel.windowNumber, overlayID ?? -1)
    try require(
      destination == panel.windowNumber || destination == overlayID, "outside test windows")
    let before = (sink.downs, hitCount())
    for type in [CGEventType.leftMouseDown, .leftMouseUp] {
      CGEvent(
        mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?
        .post(tap: .cghidEventTap)
    }
    spin(0.14)
    let actual = (sink.downs - before.0, hitCount() - before.1)
    print("point", x, y, "sink / Godot", actual)
    try require(actual == (solid ? (0, 1) : (1, 0)), "wrong click recipient")
  }
}
func sample(_ mode: String) throws {
  spin(0.5)
  var cpu = 0.0
  var rss = 0.0
  for _ in 0..<5 {
    spin(1)
    let task = Process()
    let pipe = Pipe()
    task.executableURL = URL(fileURLWithPath: "/bin/ps")
    task.arguments = ["-p", String(pid), "-o", "%cpu=,rss="]
    task.standardOutput = pipe
    try task.run()
    task.waitUntilExit()
    let values = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
      .split(whereSeparator: { $0.isWhitespace }).compactMap { Double($0) }
    try require(values.count == 2, "sample failed")
    cpu += values[0]
    rss += values[1]
  }
  print(mode, String(format: "5 samples, CPU %.2f%% RSS %.1f MiB", cpu / 5, rss / 5120))
}

func audit() throws {
  defer { panel.orderOut(nil) }
  for stage in 0...5 {
    let url = dir.appendingPathComponent("ready\(stage)")
    let limit = Date().addingTimeInterval(10)
    while !FileManager.default.fileExists(atPath: url.path), Date() < limit { spin(0.05) }
    spin(0.12)
    let info = try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: url))
    let list = windows().filter { $0[kCGWindowOwnerPID as String] as? Int32 == pid }
    guard let native = list.max(by: { rect($0).height < rect($1).height }) else {
      throw Failure.invalid("no Godot window")
    }
    let box = rect(native)
    print(
      "stage", stage, "frame", box, "alpha", info.alpha, "layer",
      native[kCGWindowLayer as String] ?? "?")
    let zoom = (stage == 2 || stage == 5) ? 1.4 : 1.0
    let test = stage == 1 || stage == 2
    try require(
      info.alpha && abs(box.width - 160 * zoom) <= 1 && abs(box.height - 360 * zoom) <= 1,
      "alpha or size mismatch")
    try require(
      abs(height - box.midY - frame.midY) <= 1
        && (test ? abs(box.minX - frame.minX - 180) : abs(box.maxX - frame.maxX)) <= 1,
      "position mismatch")
    try require(
      native[kCGWindowLayer as String] as? Int == NSWindow.Level.floating.rawValue,
      "unexpected layer")
    if test && (clicks || (tracking && stage == 1)) {
      panel.orderFrontRegardless()
      spin(0.15)
      if clicks { try checkClicks(box) }
      if tracking && stage == 1 {
        guard let id = native[kCGWindowNumber as String] as? Int else {
          throw Failure.invalid("missing ID")
        }
        try checkTracking(box, id)
      }
      panel.orderOut(nil)
    }
    if stage == 3 || stage == 4 { try sample(stage == 3 ? "idle" : "motion") }
    try Data().write(to: dir.appendingPathComponent("next\(stage)"))
  }
}
_ = NSApplication.shared
NSApp.setActivationPolicy(.accessory)
NSApp.finishLaunching()
do { try audit() } catch {
  print("FAILED", error)
  exit(1)
}
