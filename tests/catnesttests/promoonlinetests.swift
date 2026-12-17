import XCTest
@testable import CatNestLib

/// 在线兑换码：服务器给的 JSON 能不能读、读出来的码能不能兑换
final class PromoOnlineTests: XCTestCase {
    // 这一行是 Supabase 的 add_promo(' test-Code9 ', 50, 1) 真算出来的，用来确认两边算法一致
    private let serverRow = """
    [{"id":"online-20261217-8a5ac5","salt":"bd1ef87c35e5cc2a","digest":"64408321a0e9f437305699ca11ca276d3cede8236402baf6131c5269e40f07c2","fish":50,"treats":1}]
    """

    func testParsesServerRowsAndRedeems() throws {
        let entries = try XCTUnwrap(PromoStore.parseOnline(Data(serverRow.utf8)))
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(
            PromoStore.redeem("  test-code9 ", alreadyRedeemed: [], entries: entries),
            .redeemed(id: "online-20261217-8a5ac5", fishReward: 50, treatReward: 1))
        XCTAssertEqual(PromoStore.redeem("TEST-CODE9", alreadyRedeemed: ["online-20261217-8a5ac5"], entries: entries), .alreadyRedeemed)
        XCTAssertEqual(PromoStore.redeem("WRONG", alreadyRedeemed: [], entries: entries), .invalid)
    }

    func testSkipsBrokenRows() throws {
        let json = """
        [{"id":"ok","salt":"s","digest":"\(String(repeating: "a", count: 64))","fish":5},
         {"id":"short","salt":"s","digest":"abc","fish":5},
         {"salt":"s","digest":"\(String(repeating: "b", count: 64))"},
         {"id":"neg","salt":"s","digest":"\(String(repeating: "C", count: 64))","fish":-9,"treats":-1}]
        """
        let entries = try XCTUnwrap(PromoStore.parseOnline(Data(json.utf8)))
        XCTAssertEqual(entries.map(\.id), ["ok", "neg"])
        XCTAssertEqual(entries[0].treatReward, 0)                       // 没写猫条 = 0
        XCTAssertEqual(entries[1].fishReward, 0)                        // 负数当 0
        XCTAssertEqual(entries[1].digestHex, String(repeating: "c", count: 64))   // 统一小写
    }

    func testNotAnArrayIsNil() {
        XCTAssertNil(PromoStore.parseOnline(Data(#"{"message":"error"}"#.utf8)))
        XCTAssertNil(PromoStore.parseOnline(Data("not json".utf8)))
        XCTAssertEqual(PromoStore.parseOnline(Data("[]".utf8))?.count, 0)
    }

    func testBuiltInCodesStillWorkOffline() {
        // 写在 App 里的两个码不受影响：id 还在，和线上的 id 不会撞
        XCTAssertEqual(PromoStore.catalog.map(\.id), ["promo-2026-01", "promo-2026-02"])
        XCTAssertTrue(PromoStore.catalog.allSatisfy { !$0.id.hasPrefix("online-") })
    }
}
