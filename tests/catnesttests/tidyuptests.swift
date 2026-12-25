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

    private func edges(_ items: [Item], _ xs: [Double]) -> [(lo: Double, hi: Double)] {
        zip(items, xs).map { ($1 - $0.left, $1 + $0.right) }.sorted { $0.0 < $1.0 }.map { (lo: $0.0, hi: $0.1) }
    }

    /// 地方够：高的靠最外面，贴着两边，间隔都是 gap，中间空出来
    func testTwoSidesPutsTallOutsideAndOpensMiddle() {
        let items = [Item(left: 10, right: 10, height: 5), Item(left: 20, right: 20, height: 50),
                     Item(left: 15, right: 15, height: 30), Item(left: 10, right: 10, height: 8)]
        let xs = TidyLayout.twoSides(items, minX: 0, maxX: 500, gap: 10)
        XCTAssertEqual(xs[1], 30)               // 最高的在最左
        XCTAssertEqual(xs[2], 475)              // 第二高的在最右
        let e = edges(items, xs)
        for i in 1..<e.count { XCTAssertGreaterThanOrEqual(e[i].lo - e[i - 1].hi, 10) }
        XCTAssertGreaterThan(zip(e.dropFirst(), e).map { $0.lo - $1.hi }.max()!, 300)
    }

    /// 地方不够宽松：间隔一样小，还是不重叠
    func testTwoSidesShrinksGapEvenly() {
        let items = (0..<4).map { Item(left: 20, right: 20, height: Double($0)) }
        let e = edges(items, TidyLayout.twoSides(items, minX: 0, maxX: 170, gap: 10))
        for i in 1..<e.count { XCTAssertEqual(e[i].lo - e[i - 1].hi, 2, accuracy: 0.001) }
        XCTAssertEqual(e[0].lo, 2, accuracy: 0.001)
    }

    /// 怎么都放不下：一样多地叠一点，但都不出界
    func testTwoSidesOverlapsEvenlyButStaysInside() {
        let items = (0..<5).map { Item(left: 20, right: 20, height: Double($0)) }
        let e = edges(items, TidyLayout.twoSides(items, minX: 0, maxX: 160, gap: 10))
        XCTAssertEqual(e.first!.lo, 0, accuracy: 0.001)
        XCTAssertEqual(e.last!.hi, 160, accuracy: 0.001)
        for i in 1..<e.count { XCTAssertEqual(e[i].lo - e[i - 1].hi, -10, accuracy: 0.001) }
        XCTAssertEqual(TidyLayout.twoSides([], minX: 0, maxX: 10, gap: 1), [])
    }

    /// 全屏小屋：放得下才放大，最多 1.6 倍；一格是 0.5 的倍数
    func testRoomScale() {
        XCTAssertEqual(TidyLayout.roomScale(totalWidth: 500, tallest: 200, ground: 1600, ceiling: 600, pixel: 3), 1.5)
        XCTAssertEqual(TidyLayout.roomScale(totalWidth: 1500, tallest: 200, ground: 1600, ceiling: 600, pixel: 3), 1)
        XCTAssertEqual(TidyLayout.roomScale(totalWidth: 500, tallest: 500, ground: 1600, ceiling: 600, pixel: 3), 3.5 / 3, accuracy: 1e-9)
        XCTAssertEqual(TidyLayout.roomScale(totalWidth: 0, tallest: 0, ground: 1600, ceiling: 600, pixel: 3), 1)
    }
}
