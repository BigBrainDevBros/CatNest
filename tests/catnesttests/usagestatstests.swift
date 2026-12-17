import XCTest
@testable import CatNestLib

final class UsageStatsTests: XCTestCase {
    func testDayStringIsUTC() {
        // 2026-12-17 23:30 UTC：北京已经是 18 号，但统计按 UTC 算
        let date = Date(timeIntervalSince1970: 1_797_550_200)
        XCTAssertEqual(UsageStats.dayString(date), "2026-12-17")
    }

    func testPingAtMostOncePerDay() {
        XCTAssertTrue(UsageStats.shouldPing(enabled: true, lastDay: nil, today: "2026-12-17"))
        XCTAssertFalse(UsageStats.shouldPing(enabled: true, lastDay: "2026-12-17", today: "2026-12-17"))
        XCTAssertTrue(UsageStats.shouldPing(enabled: true, lastDay: "2026-12-16", today: "2026-12-17"))
    }

    func testNothingSentWhenDisabled() {
        XCTAssertFalse(UsageStats.shouldPing(enabled: false, lastDay: nil, today: "2026-12-17"))
        XCTAssertFalse(UsageStats.shouldPing(enabled: false, lastDay: "2026-12-16", today: "2026-12-17"))
    }

    func testBodyHoldsOnlyIDVersionAndPlatform() throws {
        let data = UsageStats.body(id: "00000000-0000-4000-8000-000000000000", version: "0.9.0", platform: "mac")
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])
        XCTAssertEqual(obj, ["p_id": "00000000-0000-4000-8000-000000000000", "p_version": "0.9.0", "p_platform": "mac"])
    }
}
