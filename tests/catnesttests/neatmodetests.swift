import XCTest
@testable import CatNestLib

final class NeatModeTests: XCTestCase {
    /// 一个地方只睡一只：先小房子，再爬架，再游乐屋，最后睡空地
    func testOnePetPerBed() {
        var b = NeatBeds()
        b.cats = (0..<12).map { _ in UUID() }
        b.dogs = (0..<3).map { _ in UUID() }
        b.tigers = [UUID(), UUID()]
        b.snakes = [UUID(), UUID()]
        b.catHouse = true; b.dogBed = true; b.tigerDen = true; b.terrarium = true; b.playhouse = true
        b.dogHouseBeds = 1
        b.treeSpots = Array(0...8)
        let out = b.assign()
        XCTAssertEqual(out.count, 19, "每只都有地方")
        XCTAssertEqual(out[b.cats[0]], .home)
        XCTAssertEqual(out[b.cats[1]], .tree(7))
        XCTAssertEqual(out[b.cats[9]], .upstairs(0))
        XCTAssertEqual(out[b.tigers[1]], .downstairs)
        XCTAssertEqual(out[b.dogs[0]], .dogHouse(0))
        XCTAssertEqual(out[b.dogs[1]], .home)
        for group in [b.cats, b.dogs, b.tigers, b.snakes] {
            let beds = group.compactMap { out[$0] }
            for (i, x) in beds.enumerated() { XCTAssertFalse(beds[..<i].contains(x), "\(x) 睡了两只") }
        }
        let shared = out.values.filter { [.upstairs(0), .upstairs(1), .downstairs].contains($0) }
        XCTAssertEqual(shared.count, 3, "游乐屋每个位置也只有一只")
    }

    /// 什么都没买：隔开睡在空地上，不叠在一起
    func testFloorSleepersKeepApart() {
        var b = NeatBeds()
        b.cats = (0..<4).map { _ in UUID() }
        XCTAssertEqual(b.assign()[b.cats[3]], .floor(3, of: 4))
        let xs = (0..<4).map { NeatBeds.floorX($0, of: 4, from: 100, to: 900, step: 120) }
        XCTAssertEqual(xs, [160, 280, 400, 520])
        XCTAssertLessThan(NeatBeds.floorX(9, of: 10, from: 0, to: 100, step: 120), 100)
    }

    /// 醒着的不睡觉，只是少走动；困了才睡
    func testAwakePetsStayPutInsteadOfSleeping() {
        let rolls = stride(from: 0.0, to: 1.0, by: 0.01)
        let awake = rolls.map { NeatRules.next(atPlace: true, sleepy: false, roll: $0) }
        XCTAssertFalse(awake.contains(.sleep))
        XCTAssertEqual(awake.filter { $0 == .stroll }.count, 10)
        XCTAssertTrue(rolls.allSatisfy { NeatRules.next(atPlace: true, sleepy: true, roll: $0) == .sleep })
        XCTAssertTrue(rolls.allSatisfy { NeatRules.next(atPlace: false, sleepy: true, roll: $0) == .goHome })
        XCTAssertLessThan(rolls.filter { NeatRules.dozy(hour: 12, roll: $0) }.count, rolls.filter { NeatRules.dozy(hour: 23, roll: $0) }.count)
    }

    func testWidestGapIsBetweenBuildings() {
        let g = NeatBeds.widestGap([(700, 900), (0, 200), (150, 300)], minX: 0, maxX: 1000)
        XCTAssertEqual(g.0, 300); XCTAssertEqual(g.1, 700)
    }

    /// 在游乐屋待着：每一段接得上，走到自己的位置就不动了；之后走出去
    func testSleepoverPathIsContinuous() {
        for bed in [NeatBed.upstairs(0), .upstairs(1), .downstairs] {
            let go = PlayTour.stayLegs(bed, start: -36), back = PlayTour.leaveLegs(bed)
            for legs in [go, back] {
                for (a, c) in zip(legs, legs.dropFirst()) { XCTAssertEqual(a.to, c.from) }
            }
            XCTAssertEqual(PlayTour.spot(go, at: 5000)?.motion, .stay)
            XCTAssertEqual(PlayTour.spot(go, at: 5000)?.at, back.first?.from)
            XCTAssertEqual(back.last?.to, SIMD2(PlayTour.exitX, 0))
        }
    }

    /// 全屏小屋是普通窗口，能被别的窗口盖住，宠物在它上面
    func testRoomSitsAtNormalLevel() {
        MainActor.assumeIsolated {
            XCTAssertEqual(FullscreenRoomController.level.rawValue, 0)
            XCTAssertLessThan(FullscreenRoomController.level.rawValue, PetPanel.Layer.toys.rawValue)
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
