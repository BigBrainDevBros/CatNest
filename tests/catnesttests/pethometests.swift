import XCTest
@testable import CatNestLib

/// 送的小家：什么时候摆出来、床有没有被占、画出来的样子
final class PetHomeTests: XCTestCase {
    func testHomesAppearOnlyWithThatPet() {
        XCTAssertTrue(PetHomeRules.wanted(.catHouse, cats: 1, snakes: 0))
        XCTAssertFalse(PetHomeRules.wanted(.catHouse, cats: 0, snakes: 2))
        XCTAssertTrue(PetHomeRules.wanted(.terrarium, cats: 0, snakes: 1))
        XCTAssertFalse(PetHomeRules.wanted(.terrarium, cats: 3, snakes: 0))
    }

    func testBedTaken() {
        XCTAssertTrue(PetHomeRules.bedTaken(bedX: 100, sleepersX: [90, 300], tolerance: 20))
        XCTAssertFalse(PetHomeRules.bedTaken(bedX: 100, sleepersX: [130], tolerance: 20))
        XCTAssertFalse(PetHomeRules.bedTaken(bedX: 100, sleepersX: [], tolerance: 20))
    }

    /// 狗窝住得下就不用狗垫；游乐屋买了才有
    func testNewHomesAppearWhenNeeded() {
        XCTAssertTrue(PetHomeRules.wanted(.dogBed, cats: 0, snakes: 0, dogs: 1))
        XCTAssertFalse(PetHomeRules.wanted(.dogBed, cats: 0, snakes: 0, dogs: 2, dogHouseFits: 2))
        XCTAssertTrue(PetHomeRules.wanted(.dogBed, cats: 0, snakes: 0, dogs: 3, dogHouseFits: 2))
        XCTAssertTrue(PetHomeRules.wanted(.tigerDen, cats: 0, snakes: 0, tigers: 1))
        XCTAssertFalse(PetHomeRules.wanted(.playhouse, cats: 2, snakes: 1, dogs: 1, tigers: 1))
        XCTAssertTrue(PetHomeRules.wanted(.playhouse, cats: 0, snakes: 0, playhouseLevel: 1))
    }

    func testUpgradePricesStopAtMaxLevel() {
        for kind in PetHomeKind.allCases where !kind.isBranch {
            XCTAssertNotNil(PetHomeRules.nextPrice(kind, level: 1))
            XCTAssertNil(PetHomeRules.nextPrice(kind, level: PetHomeRules.maxLevel))
        }
        XCTAssertEqual(PetHomeRules.nextPrice(.playhouse, level: 0), 300)
        XCTAssertEqual(PetHomeRules.comfort(level: 1), 0)
        XCTAssertGreaterThan(PetHomeRules.comfort(level: 3), PetHomeRules.comfort(level: 2))
    }

    /// 每一级、布置过没有，都不能画出画布，也不能比 halfWidth 宽（升级不占更多地方）
    func testArtFitsCanvasAndIsCentred() {
        for kind in PetHomeKind.allCases {
            for (level, furnished) in [(1, false), (2, false), (3, false), (1, true), (3, true)] {
                let g = PetHomeArt.draw(kind, level: level, furnished: furnished)
                XCTAssertEqual(g.width, PetHomeArt.size(kind).w)
                XCTAssertEqual(g.height, PetHomeArt.size(kind).h)
                var minX = Int.max, maxX = Int.min, maxY = Int.min
                for y in 0..<g.height {
                    for x in 0..<g.width where g[x, y] != .clear {
                        minX = min(minX, x); maxX = max(maxX, x); maxY = max(maxY, y)
                    }
                }
                XCTAssertGreaterThan(minX, 0, "\(kind) 左边不能贴着画布")
                XCTAssertLessThan(maxX, g.width - 1, "\(kind) 右边不能贴着画布")
                XCTAssertLessThan(maxY, g.height - 1, "\(kind) 上面不能贴着画布")
                XCTAssertLessThanOrEqual(maxY, PetHomeArt.topRow(kind) + 1, "\(kind) topRow 要包住整张图")
                let half = PetHomeArt.half(kind), c = PetHomeArt.center(kind)
                XCTAssertGreaterThanOrEqual(minX, c - half - 1, "\(kind)")
                XCTAssertLessThanOrEqual(maxX, c + half, "\(kind)")
            }
        }
    }

    func testEachLevelLooksDifferent() {
        for kind in PetHomeKind.allCases where !kind.isBranch {
            let shots = (1...3).map { level -> [Ink] in
                let g = PetHomeArt.draw(kind, level: level)
                return (0..<g.height).flatMap { y in (0..<g.width).map { g[$0, y] } }
            }
            XCTAssertNotEqual(shots[0], shots[1], "\(kind)")
            XCTAssertNotEqual(shots[1], shots[2], "\(kind)")
        }
    }

    func testCatDoorIsOpenAtTheBedAndClosedAbove() {
        let d = PetHomeArt.catDoor
        XCTAssertTrue(PetHomeArt.inCatDoor(PetHomeArt.cx, PetHomeArt.foot + 2))
        XCTAssertFalse(PetHomeArt.inCatDoor(PetHomeArt.cx, d.top + 1))
        XCTAssertFalse(PetHomeArt.inCatDoor(d.x0, d.top), "拱门上角是圆的")
    }
}
