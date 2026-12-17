import XCTest
@testable import CatNestLib

/// 送人、回来做客的纯逻辑
final class GiveAwayTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)   // 整秒，iso8601 存档不丢精度

    private func catPet(next: Date, name: String = "Mochi") -> GivenPet {
        let r = CatRecord(name: name, coat: .random(), sex: .female)
        return GivenPet(kind: .cat, cat: r, givenAt: base, nextVisitAt: next)
    }

    private func dogPet(next: Date, name: String = "Biscuit") -> GivenPet {
        GivenPet(kind: .dog, dog: DogRecord(name: name, look: .random(), bond: 10), givenAt: base, nextVisitAt: next)
    }

    private func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }

    private func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    func testNextVisitIsTwoToFourDaysLater() {
        let day: Double = 86400
        let earliest = GiveAwayRules.nextVisit(after: base, debug: false, roll: 0)
        let latest = GiveAwayRules.nextVisit(after: base, debug: false, roll: 1)
        XCTAssertEqual(earliest.timeIntervalSince(base), 2 * day, accuracy: 0.001)
        XCTAssertEqual(latest.timeIntervalSince(base), 4 * day, accuracy: 0.001)
        for _ in 0..<200 {
            let gap = GiveAwayRules.nextVisit(after: base, debug: false).timeIntervalSince(base)
            XCTAssertGreaterThanOrEqual(gap, 2 * day)
            XCTAssertLessThanOrEqual(gap, 4 * day)
        }
        // 调试模式：20 秒后就来
        let debug = GiveAwayRules.nextVisit(after: base, debug: true)
        XCTAssertEqual(debug.timeIntervalSince(base), 20, accuracy: 0.001)
    }

    func testStayIsTwentyToFortyMinutes() {
        XCTAssertEqual(GiveAwayRules.stay(debug: false, roll: 0), 20 * 60, accuracy: 0.001)
        XCTAssertEqual(GiveAwayRules.stay(debug: false, roll: 1), 40 * 60, accuracy: 0.001)
        for _ in 0..<200 {
            let s = GiveAwayRules.stay(debug: false)
            XCTAssertGreaterThanOrEqual(s, 20 * 60)
            XCTAssertLessThanOrEqual(s, 40 * 60)
        }
        XCTAssertEqual(GiveAwayRules.stay(debug: true), 60, accuracy: 0.001)
    }

    func testDueCheckPicksOnlyOneOverdueVisit() {
        let notYet = dogPet(next: base.addingTimeInterval(3600), name: "A")
        let overdue = dogPet(next: base.addingTimeInterval(-10 * 86400), name: "B")   // 关了很多天
        let alsoDue = dogPet(next: base.addingTimeInterval(-60), name: "C")
        XCTAssertFalse(GiveAwayRules.isDue(notYet, now: base))
        XCTAssertTrue(GiveAwayRules.isDue(overdue, now: base))
        XCTAssertTrue(GiveAwayRules.isDue(notYet, now: base.addingTimeInterval(3600)))

        XCTAssertNil(GiveAwayRules.nextDueIndex([], now: base))
        XCTAssertNil(GiveAwayRules.nextDueIndex([notYet], now: base))
        // 两个都到时间了：先来等得最久的那个，而且一次只来一个
        XCTAssertEqual(GiveAwayRules.nextDueIndex([notYet, alsoDue, overdue], now: base), 2)
    }

    func testGivenAwayCatsNeverComeBack() {
        let cat = catPet(next: base.addingTimeInterval(-10 * 86400), name: "Cat")   // 早就"到时间"了
        let dog = dogPet(next: base.addingTimeInterval(-60), name: "Dog")
        XCTAssertFalse(GiveAwayRules.comesBack(cat))
        XCTAssertTrue(GiveAwayRules.comesBack(dog))
        XCTAssertNil(GiveAwayRules.nextDueIndex([cat], now: base))
        // 猫等得再久也轮不到它：回来的是狗
        XCTAssertEqual(GiveAwayRules.nextDueIndex([cat, dog], now: base), 1)
    }

    func testCanStartVisitOnlyWhenCalm() {
        XCTAssertTrue(GiveAwayRules.canStartVisit(running: true, hidden: false, normalContext: true, otherVisit: false))
        XCTAssertFalse(GiveAwayRules.canStartVisit(running: false, hidden: false, normalContext: true, otherVisit: false))
        XCTAssertFalse(GiveAwayRules.canStartVisit(running: true, hidden: true, normalContext: true, otherVisit: false))
        XCTAssertFalse(GiveAwayRules.canStartVisit(running: true, hidden: false, normalContext: false, otherVisit: false))
        XCTAssertFalse(GiveAwayRules.canStartVisit(running: true, hidden: false, normalContext: true, otherVisit: true))
    }

    func testCanGiveAwayRules() {
        XCTAssertNil(GiveAwayRules.catBlock(isStray: false, isVisitor: false, residentCats: 2))
        XCTAssertEqual(GiveAwayRules.catBlock(isStray: false, isVisitor: false, residentCats: 1), .onlyPet)
        XCTAssertEqual(GiveAwayRules.catBlock(isStray: true, isVisitor: false, residentCats: 3), .visitor)
        XCTAssertEqual(GiveAwayRules.catBlock(isStray: false, isVisitor: true, residentCats: 3), .visitor)

        XCTAssertNil(GiveAwayRules.dogBlock(isVisitor: false, isOut: false))
        XCTAssertEqual(GiveAwayRules.dogBlock(isVisitor: false, isOut: true), .outOnWalk)
        XCTAssertEqual(GiveAwayRules.dogBlock(isVisitor: true, isOut: false), .visitor)
    }

    func testDebugPrimingBringsVisitsForward() {
        let far = catPet(next: base.addingTimeInterval(3 * 86400), name: "Far")
        let soon = catPet(next: base.addingTimeInterval(5), name: "Soon")
        let primed = GiveAwayRules.debugPrimed([far, soon], launchedAt: base)
        XCTAssertEqual(primed[0].nextVisitAt, base.addingTimeInterval(20))
        XCTAssertEqual(primed[1].nextVisitAt, base.addingTimeInterval(5))      // 本来就更早的不动
    }

    func testGivenPetRoundTrip() throws {
        var cat = catPet(next: base.addingTimeInterval(2 * 86400))
        cat.visits = 3
        cat.lastVisitAt = base.addingTimeInterval(-86400)
        cat.cat?.affinities = ["friend": 0.6]
        let dogRecord = DogRecord(name: "Biscuit", look: .random(), bond: 42)
        let dog = GivenPet(kind: .dog, dog: dogRecord, givenAt: base, nextVisitAt: base.addingTimeInterval(86400))

        let data = try encoder().encode([cat, dog])
        let back = try decoder().decode([GivenPet].self, from: data)
        XCTAssertEqual(back.count, 2)
        XCTAssertEqual(back[0].kind, .cat)
        XCTAssertEqual(back[0].name, "Mochi")
        XCTAssertEqual(back[0].petID, cat.cat?.id)
        XCTAssertEqual(back[0].visits, 3)
        XCTAssertEqual(back[0].nextVisitAt, cat.nextVisitAt)
        XCTAssertEqual(back[0].lastVisitAt, cat.lastVisitAt)
        XCTAssertEqual(back[0].cat?.affinities?["friend"] ?? 0, 0.6, accuracy: 0.0001)
        XCTAssertNil(back[0].dog)
        XCTAssertEqual(back[1].kind, .dog)
        XCTAssertEqual(back[1].name, "Biscuit")
        XCTAssertEqual(back[1].petID, dogRecord.id)
        XCTAssertEqual(back[1].dog?.bond ?? 0, 42, accuracy: 0.0001)
        XCTAssertEqual(back[1].visits, 0)
        XCTAssertNil(back[1].cat)
    }

    func testGivenPetWithoutNewFieldsStillDecodes() throws {
        // 早一点的存档：没有 visits、lastVisitAt
        let r = CatRecord(name: "Old", coat: .random(), sex: .male)
        let catJSON = String(decoding: try encoder().encode(r), as: UTF8.self)
        let json = """
        {"kind": "cat", "cat": \(catJSON), "givenAt": "2026-12-01T00:00:00Z", "nextVisitAt": "2026-12-03T00:00:00Z"}
        """
        let pet = try decoder().decode(GivenPet.self, from: Data(json.utf8))
        XCTAssertEqual(pet.kind, .cat)
        XCTAssertEqual(pet.name, "Old")
        XCTAssertEqual(pet.visits, 0)
        XCTAssertNil(pet.lastVisitAt)
    }

    func testOldSaveWithoutGivenAwayDecodes() throws {
        let save = SaveData.newCat()
        let data = try encoder().encode(save)
        var dict = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        dict.removeValue(forKey: "givenAway")
        let old = try JSONSerialization.data(withJSONObject: dict)
        let reloaded = try decoder().decode(SaveData.self, from: old)
        XCTAssertNil(reloaded.givenAway)

        // 有送走的宠物：存了再读，还在
        var withPets = save
        withPets.givenAway = [catPet(next: base)]
        let again = try decoder().decode(SaveData.self, from: try encoder().encode(withPets))
        XCTAssertEqual(again.givenAway?.count, 1)
        XCTAssertEqual(again.givenAway?.first?.name, "Mochi")
    }
}
