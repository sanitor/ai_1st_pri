import Cocoa
import FlutterMacOS
import XCTest
@testable import ai_1st_school_overlay

class RunnerTests: XCTestCase {
  private let bounds = NSRect(x: 0, y: 0, width: 300, height: 800)
  private var regions = OverlayHitRegions()

  override func setUp() {
    super.setUp()
    regions.rectangles = [NSRect(x: 68, y: 12, width: 220, height: 230)]
  }

  func testDockRespectsVisibleFrameOnAnotherDisplay() {
    let visible = NSRect(x: -1920, y: 45, width: 1900, height: 1000)
    XCTAssertEqual(classroomFrame(in: visible), NSRect(x: -830, y: 45, width: 810, height: 1000))
    let narrow = NSRect(x: 1300, y: -320, width: 720, height: 900)
    XCTAssertEqual(classroomFrame(in: narrow), narrow)
  }

  func testStationaryPointerTracksChangingLayout() {
    let cursor = NSPoint(x: 100, y: 700)
    XCTAssertTrue(regions.contains(cursor, in: bounds))
    XCTAssertTrue(regions.contains(cursor, in: bounds))
    XCTAssertFalse(regions.contains(cursor, in: NSRect(x: 0, y: 0, width: 300, height: 1000)))
    XCTAssertTrue(regions.contains(cursor, in: bounds))
    regions.rectangles = []
    XCTAssertFalse(regions.contains(cursor, in: bounds))
    regions.rectangles = [bounds]
    XCTAssertTrue(regions.contains(cursor, in: bounds))
    XCTAssertFalse(regions.contains(NSPoint(x: -1, y: 700), in: bounds))
  }

  func testInteractiveRegionConvertsFromAppKitToFlutterCoordinates() {
    XCTAssertTrue(
      regions.contains(NSPoint(x: 100, y: 700), in: bounds)
    )
  }

  func testTransparentRegionFallsThrough() {
    XCTAssertFalse(
      regions.contains(NSPoint(x: 20, y: 400), in: bounds)
    )
  }
}
