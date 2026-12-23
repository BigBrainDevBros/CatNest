import XCTest
@testable import CatNestLib

final class NeatModeTests: XCTestCase {
    /// 第一只猫睡软垫正中，后面的左右交替往外挤
    func testNestSpotsAlternateAroundBed() {
        let xs = (0..<5).map { NeatRules.nestX(bed: 100, index: $0, step: 10, limit: 50) }
        XCTAssertEqual(xs, [100, 90, 110, 80, 120])
    }

    /// 猫再多也不会挤出小房子
    func testNestSpotsStayInsideHouse() {
        for i in 0..<20 {
            let x = NeatRules.nestX(bed: 0, index: i, step: 18, limit: 40)
            XCTAssertLessThanOrEqual(abs(x), 40)
        }
    }

    /// 放回原样：地面没变就回到原处，地面换了按比例放
    func testSpotsRestoreOnSameAndMovedGround() {
        let a = Floor(y: 0, minX: 100, maxX: 500), b = Floor(y: 50, minX: 1000, maxX: 1200)
        let f = NeatRules.fraction(of: 200, on: a)
        XCTAssertEqual(NeatRules.x(at: f, on: a), 200, accuracy: 0.001)
        XCTAssertEqual(NeatRules.x(at: f, on: b), 1050, accuracy: 0.001)
    }

    /// 老存档没有整理模式这一项：默认关
    func testTidyModeDefaultsOff() throws {
        XCTAssertNil(try JSONDecoder().decode(SaveData.self, from: Data("{}".utf8)).tidyMode)
        XCTAssertEqual(try JSONDecoder().decode(SaveData.self, from: Data(#"{"tidyMode": true}"#.utf8)).tidyMode, true)
    }

    /// 老存档没有这个开关：默认关
    func testNeatFocusDefaultsOff() throws {
        let save = try JSONDecoder().decode(SaveData.self, from: Data("{}".utf8))
        XCTAssertNil(save.neatFocus)
        let on = try JSONDecoder().decode(SaveData.self, from: Data(#"{"neatFocus": true}"#.utf8))
        XCTAssertEqual(on.neatFocus, true)
    }
}
