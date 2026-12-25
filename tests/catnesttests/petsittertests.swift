import XCTest
@testable import CatNestLib

/// 请保姆照顾
final class PetSitterTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testPrices() {
        XCTAssertEqual(SitterRules.price(big: false), 50)
        XCTAssertEqual(SitterRules.price(big: true), 100)
    }

    func testAWeekAndExtending() {
        let first = SitterRules.extended(nil, now: now)
        XCTAssertEqual(SitterRules.daysLeft(first, now: now), 7)
        XCTAssertEqual(SitterRules.daysLeft(SitterRules.extended(first, now: now), now: now), 14)
        // 过期了再请：从现在算起，不是从过期那天
        XCTAssertEqual(SitterRules.extended(now.addingTimeInterval(-9999), now: now), first)
        XCTAssertNil(SitterRules.daysLeft(first, now: first))
        XCTAssertEqual(SitterRules.daysLeft(first, now: first.addingTimeInterval(-60)), 1)
        XCTAssertNil(SitterRules.daysLeft(nil, now: now))
    }

    func testFeedsOnlyWhenNeededAndBeforeAnyoneIsHungry() {
        XCTAssertEqual(SitterRules.fed(0.8), 0.8)
        XCTAssertEqual(SitterRules.fed(0.4), SitterRules.feedTo)
        XCTAssertFalse(Needs(fullness: SitterRules.feedBelow).isHungry)
        XCTAssertFalse(DogNeeds(fullness: SitterRules.feedBelow).isHungry)
    }

    func testSaveKeepsSittersAndOldSavesLoad() throws {
        XCTAssertNil(try JSONDecoder().decode(SaveData.self, from: Data("{}".utf8)).sitters)
        var s = try JSONDecoder().decode(SaveData.self, from: Data("{}".utf8))
        s.sitters = ["a": now]
        XCTAssertEqual(try JSONDecoder().decode(SaveData.self, from: JSONEncoder().encode(s)).sitters, ["a": now])
    }
}
