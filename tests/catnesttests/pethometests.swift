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

    func testArtFitsCanvasAndIsCentred() {
        for kind in PetHomeKind.allCases {
            let g = PetHomeArt.draw(kind)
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
            // 左右差不多对称地摆在中心线两边，halfWidth 和画出来的一样宽（描边多一格）
            let half = PetHomeArt.half(kind)
            XCTAssertGreaterThanOrEqual(minX, PetHomeArt.cx - half - 1)
            XCTAssertLessThanOrEqual(maxX, PetHomeArt.cx + half)
        }
    }

    func testCatDoorIsOpenAtTheBedAndClosedAbove() {
        let d = PetHomeArt.catDoor
        XCTAssertTrue(PetHomeArt.inCatDoor(PetHomeArt.cx, PetHomeArt.foot + 2))
        XCTAssertFalse(PetHomeArt.inCatDoor(PetHomeArt.cx, d.top + 1))
        XCTAssertFalse(PetHomeArt.inCatDoor(d.x0, d.top), "拱门上角是圆的")
    }
}
