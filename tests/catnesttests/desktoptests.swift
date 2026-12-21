// tests/catnesttests/desktoptests.swift — Desktoptests implementation.

import XCTest
@testable import CatNestLib

final class DesktopTests: XCTestCase {
    func testSafePerchRangeExcludesTrafficLights() {
        let win = CGRect(x: 100, y: 200, width: 400, height: 300)
        let vf = CGRect(x: 0, y: 60, width: 1440, height: 840)
        let range = Terrain.safePerchRange(windowFrame: win, visibleFrame: vf, halfWidth: 30)
        XCTAssertNotNil(range)
        XCTAssertGreaterThanOrEqual(range!.lowerBound, 184)
        XCTAssertLessThanOrEqual(range!.upperBound, 466)

        let tinyWin = CGRect(x: 100, y: 200, width: 110, height: 100)
        XCTAssertNil(Terrain.safePerchRange(windowFrame: tinyWin, visibleFrame: vf, halfWidth: 30))
    }

    func testAdjacentScreenDetection() {
        let primary = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let rightMonitor = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        let leftMonitor = CGRect(x: -1280, y: 0, width: 1280, height: 800)
        let screens = [primary, rightMonitor, leftMonitor]

        XCTAssertEqual(Terrain.adjacentScreen(from: primary, screens: screens, movingRight: true), rightMonitor)
        XCTAssertEqual(Terrain.adjacentScreen(from: primary, screens: screens, movingRight: false), leftMonitor)
        XCTAssertNil(Terrain.adjacentScreen(from: rightMonitor, screens: screens, movingRight: true))
    }
}
