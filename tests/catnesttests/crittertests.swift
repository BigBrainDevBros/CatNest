import XCTest
@testable import CatNestLib

/// 小鸟和仓鼠：规则、存档、每个姿势都画得出来
final class CritterTests: XCTestCase {
    func testPricesStopWhenFull() {
        for kind in CritterKind.allCases {
            XCTAssertNotNil(CritterRules.price(kind, owned: 0))
            XCTAssertGreaterThan(CritterRules.price(kind, owned: 1)!, CritterRules.price(kind, owned: 0)!)
            XCTAssertNil(CritterRules.price(kind, owned: CritterRules.maxEach))
            XCTAssertNil(CritterRules.price(kind, owned: -1))
        }
    }

    func testCalmMeansNoFlyingOrRunning() {
        for kind in CritterKind.allCases {
            let acts = CritterRules.weights(kind, .init(calm: true)).filter { $0.0 > 0 }.map(\.1)
            XCTAssertTrue(acts.contains(.sleep))
            for noisy in [Critter.Act.fly, .move, .wheel, .sing] { XCTAssertFalse(acts.contains(noisy), "\(kind) \(noisy)") }
        }
    }

    func testEachKindOnlyDoesItsOwnThings() {
        XCTAssertFalse(CritterRules.weights(.bird, .init()).contains { $0.1 == .wheel })
        XCTAssertFalse(CritterRules.weights(.hamster, .init()).contains { $0.1 == .fly })
    }

    func testBirdSleepsAtNightHamsterRunsAtNight() {
        func w(_ k: CritterKind, _ a: Critter.Act, day: Bool) -> Double {
            CritterRules.weights(k, .init(daytime: day)).first { $0.1 == a }!.0
        }
        XCTAssertGreaterThan(w(.bird, .sleep, day: false), w(.bird, .sleep, day: true))
        XCTAssertGreaterThan(w(.hamster, .wheel, day: false), w(.hamster, .wheel, day: true))
    }

    func testBirdOnAPerchDoesNotHopOrPeck() {
        let up = CritterRules.weights(.bird, .init(onGround: false))
        XCTAssertEqual(up.first { $0.1 == .move }?.0, 0)
        XCTAssertEqual(up.first { $0.1 == .eat }?.0, 0)
    }

    func testFlightStartsAndEndsOnTheLine() {
        XCTAssertEqual(CritterRules.flightArc(0, distance: 300), 0, accuracy: 1e-9)
        XCTAssertEqual(CritterRules.flightArc(1, distance: 300), 0, accuracy: 1e-9)
        XCTAssertGreaterThan(CritterRules.flightArc(0.5, distance: 300), 10)
        XCTAssertGreaterThanOrEqual(CritterRules.flightTime(distance: 0), 0.5)
        XCTAssertLessThanOrEqual(CritterRules.flightTime(distance: 99999), 4)
    }

    func testEveryPoseFitsTheCanvasBothWays() {
        for kind in CritterKind.allCases {
            for pose in CritterPose.allCases {
                for f in 0..<CritterArtist.frameCount(pose) {
                    for left in [false, true] {
                        let g = CritterArtist.draw(CritterKey(kind: kind, pose: pose, frame: f, facingLeft: left))
                        guard let b = g.boundingBox else { return XCTFail("\(kind) \(pose) \(f) 是空的") }
                        XCTAssertLessThan(b.maxX, CritterArtist.width)
                        XCTAssertLessThan(b.maxY, CritterArtist.height)
                        if pose != .air && !(kind == .bird && pose == .move) {
                            XCTAssertLessThanOrEqual(b.minY, CritterArtist.foot, "\(kind) \(pose) \(f) 脚要踩在地上")
                        }
                    }
                }
            }
        }
    }

    func testEveryActHasASprite() {
        for kind in CritterKind.allCases {
            for act in Critter.Act.allCases {
                let key = Critter.spriteKey(kind: kind, act: act, t: 0.7, now: 10, facingLeft: false)
                XCTAssertLessThan(key.frame, CritterArtist.frameCount(key.pose), "\(act)")
            }
        }
    }

    func testNextLookPrefersOneYouDoNotHave() {
        for _ in 0..<20 { XCTAssertEqual(CritterLook.suggest(owned: [0, 1, 3]), 2) }
        XCTAssertTrue((0..<CritterLook.count).contains(CritterLook.suggest(owned: [0, 1, 2, 3])))
    }

    func testHomesAppearOnlyWithThatPet() {
        XCTAssertTrue(PetHomeRules.wanted(.birdPerch, cats: 0, snakes: 0, birds: 1))
        XCTAssertFalse(PetHomeRules.wanted(.birdPerch, cats: 2, snakes: 2, hamsters: 2))
        XCTAssertTrue(PetHomeRules.wanted(.hamsterCage, cats: 0, snakes: 0, hamsters: 1))
        XCTAssertFalse(PetHomeRules.wanted(.hamsterCage, cats: 2, snakes: 2, birds: 2))
    }

    func testPerchBarIsWhereBirdsStand() {
        let g = PetHomeArt.draw(.birdPerch)
        for dx in [-8, 8] {
            XCTAssertNotEqual(g[PetHomeArt.cx + dx, PetHomeArt.perchRow], .clear)
        }
    }

    /// 树枝：第一根养鸟就有，后两根买了才有；两个落脚点都踩在树枝上
    func testBranches() {
        XCTAssertTrue(PetHomeRules.wanted(.branch1, cats: 0, snakes: 0, birds: 1))
        XCTAssertFalse(PetHomeRules.wanted(.branch1, cats: 1, snakes: 0))
        XCTAssertFalse(PetHomeRules.wanted(.branch2, cats: 0, snakes: 0, birds: 2))
        XCTAssertTrue(PetHomeRules.wanted(.branch3, cats: 0, snakes: 0, bought: true))
        XCTAssertEqual((1...3).map { PetHomeRules.branchPrice(owned: $0) }, [100, 150, nil])
        for k in PetHomeKind.branches {
            let g = PetHomeArt.draw(k)
            for i in 0..<2 {
                let x = PetHomeArt.center(k) + PetHomeArt.branchSpot(k, i)
                XCTAssertNotEqual(g[x, PetHomeArt.branchRow], .clear, "\(k) \(i)")
                XCTAssertTrue(PetHomeKind.birdPerch.hangs && k.hangs)
            }
        }
    }

    func testCrittersSurviveSaveRoundTrip() throws {
        var save = SaveData.newCat()
        save.critters = [CritterRecord(kind: .bird, name: "Pip", look: 2, bond: 7), CritterRecord(kind: .hamster, name: "Nut")]
        let enc = JSONEncoder(), dec = JSONDecoder()
        enc.dateEncodingStrategy = .iso8601
        dec.dateDecodingStrategy = .iso8601
        let back = try dec.decode(SaveData.self, from: enc.encode(save))
        XCTAssertEqual(back.critters?.map(\.kind), [.bird, .hamster])
        XCTAssertEqual(back.critters?.first?.look, 2)
        XCTAssertEqual(back.critters?.first?.bond, 7)
    }
}
