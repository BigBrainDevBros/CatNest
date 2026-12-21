import XCTest
@testable import CatNestLib

/// 一键整理的排法
final class TidyUpTests: XCTestCase {
    private typealias Item = TidyLayout.Item

    func testEvenGapsAndNoOverlap() throws {
        let items = [Item(left: 10, right: 10), Item(left: 20, right: 30), Item(left: 5, right: 5)]
        let xs = try XCTUnwrap(TidyLayout.centers(items, minX: 0, maxX: 200))
        // 总宽 80，剩 120，分成 4 份，每份 30
        XCTAssertEqual(xs, [40, 100, 165])
        var lastRight = 0.0
        var gaps: [Double] = []
        for (x, item) in zip(xs, items) {
            gaps.append(x - item.left - lastRight)
            lastRight = x + item.right
        }
        gaps.append(200 - lastRight)
        for g in gaps { XCTAssertEqual(g, 30, accuracy: 0.0001) }
    }

    func testTooWideReturnsNil() {
        XCTAssertNil(TidyLayout.centers([Item(left: 60, right: 60)], minX: 0, maxX: 100))
    }

    func testExactFitAndEmpty() {
        XCTAssertEqual(TidyLayout.centers([Item(left: 50, right: 50)], minX: 10, maxX: 110), [60])
        XCTAssertEqual(TidyLayout.centers([], minX: 0, maxX: 10), [])
    }

    func testPackedPutsThingsSideBySide() {
        let xs = TidyLayout.packed([Item(left: 10, right: 20), Item(left: 5, right: 5)], minX: 100)
        XCTAssertEqual(xs, [110, 135])
    }
}
