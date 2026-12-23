import XCTest
@testable import CatNestLib

/// 小老虎：规则、开局、存档、每个姿势都画得出来
final class TigerTests: XCTestCase {
    func testCalmTigerOnlyRests() {
        let w = TigerRules.weights(TigerRules.Context(calm: true))
        XCTAssertFalse(w.contains { $0.1 == .walk || $0.1 == .crouch })
        XCTAssertTrue(w.contains { $0.1 == .sleep && $0.0 > 0 })
    }

    func testPouncesOnlyWhenAToyIsAround() {
        let none = TigerRules.weights(TigerRules.Context(toyNearby: false))
        let some = TigerRules.weights(TigerRules.Context(toyNearby: true))
        XCTAssertEqual(none.first { $0.1 == .crouch }?.0, 0)
        XCTAssertGreaterThan(some.first { $0.1 == .crouch }?.0 ?? 0, 0)
    }

    func testSleepsMoreAtNight() {
        let day = TigerRules.weights(TigerRules.Context(daytime: true)).first { $0.1 == .sleep }!.0
        let night = TigerRules.weights(TigerRules.Context(daytime: false)).first { $0.1 == .sleep }!.0
        XCTAssertGreaterThan(night, day)
    }

    func testAdoptingStopsAtTwo() {
        XCTAssertEqual(TigerRules.price(owned: 0), 300)
        XCTAssertEqual(TigerRules.price(owned: 1), 400)
        XCTAssertNil(TigerRules.price(owned: 2))
        XCTAssertEqual(TigerRules.prices.count, TigerRules.maxTigers)
    }

    func testTreats() {
        XCTAssertNil(TigerRules.afterTreat(0.95), "吃饱了不吃")
        XCTAssertEqual(TigerRules.afterTreat(0.2)!, 0.55, accuracy: 1e-9)
        XCTAssertEqual(TigerRules.afterTreat(0.8), 1)
    }

    func testEveryPoseFitsTheCanvasBothWays() {
        for pose in TigerPose.allCases {
            for f in 0..<TigerArtist.frameCount(pose) {
                for left in [false, true] {
                    let g = TigerArtist.draw(TigerKey(pose: pose, frame: f, facingLeft: left))
                    guard let b = g.boundingBox else { return XCTFail("\(pose) \(f) 是空的") }
                    XCTAssertGreaterThanOrEqual(b.minX, 0)
                    XCTAssertLessThan(b.maxX, TigerArtist.width)
                    XCTAssertLessThan(b.maxY, TigerArtist.height, "\(pose) \(f) 顶到画布上面了")
                    if pose != .leap {          // 扑出去的时候本来就在空中
                        XCTAssertLessThanOrEqual(b.minY, TigerArtist.foot, "\(pose) \(f) 脚要踩在地上")
                    }
                }
            }
        }
    }

    func testEveryActHasASprite() {
        for act in Tiger.Act.allCases {
            let key = Tiger.spriteKey(act: act, t: 0.5, duration: 2, now: 10, facingLeft: false, walkedCells: 7)
            XCTAssertLessThan(key.frame, TigerArtist.frameCount(key.pose), "\(act)")
        }
    }

    func testTigerStarter() {
        var i = 0
        let roll = StarterRoll.random { i += 1; return "Pet\(i)" }
        var save = SaveData.newCat()
        StarterSetup.apply(.tiger, roll: roll, to: &save, clock: 0)
        XCTAssertEqual(save.starter, .tiger)
        XCTAssertEqual(save.cats?.count, 0)
        XCTAssertEqual(save.tigers?.first?.name, roll.tigerName)
        XCTAssertEqual(roll.petName(.tiger), roll.tigerName)
        let names = [roll.catName, roll.dogName, roll.snake.name, roll.tigerName] + roll.fishNames
        XCTAssertEqual(Set(names).count, names.count, "名字不重复")
        XCTAssertEqual(StarterSetup.residentCount(cats: 0, dogs: 0, snakes: 0, fish: 0, tigers: 1), 1)
    }

    func testTigersSurviveSaveRoundTrip() throws {
        var save = SaveData.newCat()
        save.tigers = [TigerRecord(name: "Tora", fullness: 0.4, bond: 12)]
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        let back = try dec.decode(SaveData.self, from: enc.encode(save))
        XCTAssertEqual(back.tigers?.first?.name, "Tora")
        XCTAssertEqual(back.tigers?.first?.bond, 12)
        XCTAssertNil(try dec.decode(SaveData.self, from: Data("{}".utf8)).tigers, "老存档没有老虎")
    }

    func testTigerTutorialPointsAtTheTiger() {
        let steps = TutorialStep.all(starter: .tiger, petName: "Bean")
        XCTAssertEqual(steps[0].target, .pet)
        XCTAssertTrue(steps[0].body.contains("Bean"))
    }
}
