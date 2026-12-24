import XCTest
@testable import CatNestLib

/// 圣诞限定服装：每人一套，过期不发，不能买，每个姿势都穿着
final class SantaSuitTests: XCTestCase {
    func testGivenOncePerSaveAndOnlyAtChristmas() {
        let xmas = Date(timeIntervalSince1970: 1_798_156_800)      // 2026-12-25
        XCTAssertTrue(SantaGift.due(owned: nil, awaitingStarter: false, now: xmas))
        XCTAssertTrue(SantaGift.due(owned: ["bowTie"], awaitingStarter: false, now: xmas))
        XCTAssertFalse(SantaGift.due(owned: ["santaSuit"], awaitingStarter: false, now: xmas), "领过了")
        XCTAssertFalse(SantaGift.due(owned: nil, awaitingStarter: true, now: xmas))
        XCTAssertFalse(SantaGift.due(owned: nil, awaitingStarter: false, now: SantaGift.endsAt), "过期了")
    }

    func testNotForSale() {
        XCTAssertFalse(Accessory.forSale.contains(.santaSuit))
        XCTAssertEqual(Accessory.forSale.count, Accessory.allCases.count - 1)
        XCTAssertTrue(Accessory.forSale.allSatisfy { $0.price > 0 })
    }

    func testEveryPoseWearsIt() {
        for stage in [LifeStage.kitten, .young, .adult] {
            let artist = CatArtist(coat: Coat(base: .orange, tabby: true, whiteSpotting: 0.5), dims: stage.dims, accessory: .santaSuit)
            for pose in Pose.allCases {
                let g = artist.draw(SpriteKey(pose: pose, frame: 0, eyesClosed: false, facingLeft: false))
                var red = 0
                for y in 0..<g.height { for x in 0..<g.width where g[x, y] == .accessoryPrimary { red += 1 } }
                XCTAssertGreaterThan(red, 8, "\(stage) \(pose)")
            }
        }
    }

    func testOldCatRecordsStillLoad() throws {
        let r = CatRecord(name: "a", coat: Coat(base: .orange, tabby: false, whiteSpotting: 0), sex: .male, equippedAccessory: .bowTie)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(r)) as! [String: Any]
        json["accessoryBefore"] = nil
        let back = try JSONDecoder().decode(CatRecord.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(back.accessoryBefore)
        XCTAssertEqual(back.equippedAccessory, .bowTie)
    }
}
