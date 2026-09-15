import Cocoa
import FlutterMacOS
import XCTest
@testable import ai_1st_school_overlay

class RunnerTests: XCTestCase {
  private let bounds = NSRect(x: 0, y: 0, width: 300, height: 800)
  private let regions = [NSRect(x: 68, y: 12, width: 220, height: 230)]

  func testInteractiveRegionConvertsFromAppKitToFlutterCoordinates() {
    XCTAssertTrue(
      overlayAcceptsHit(NSPoint(x: 100, y: 700), in: bounds, regions: regions)
    )
  }

  func testTransparentRegionFallsThrough() {
    XCTAssertFalse(
      overlayAcceptsHit(NSPoint(x: 20, y: 400), in: bounds, regions: regions)
    )
  }
}
