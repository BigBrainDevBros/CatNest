import XCTest
@testable import CatNestLib
#if canImport(AppKit)
import AppKit
#endif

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

    /// 为什么安静：计时在跑 > 手动 > 自动；休息时放松，但手动开着的不受影响
    func testCalmReason() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertNil(CalmReason.current(byHand: false, timer: nil))
        XCTAssertEqual(CalmReason.current(byHand: true, timer: nil), .byHand)
        XCTAssertEqual(CalmReason.current(byHand: true, timer: nil, automatic: true), .byHand)
        XCTAssertEqual(CalmReason.current(byHand: false, timer: nil, automatic: true), .automatic)

        var timer = StudyTimer()
        XCTAssertEqual(CalmReason.current(byHand: false, timer: timer), .timer, "木牌一挂上就安静")
        timer.start(at: t0)
        XCTAssertEqual(CalmReason.current(byHand: true, timer: timer), .timer)
        timer.pause(at: t0)
        XCTAssertEqual(CalmReason.current(byHand: false, timer: timer), .timer, "暂停不把东西搬回去")
        timer.skip(at: t0)
        XCTAssertEqual(timer.phase, .rest)
        XCTAssertNil(CalmReason.current(byHand: false, timer: timer), "休息：放松")
        XCTAssertEqual(CalmReason.current(byHand: true, timer: timer), .byHand, "自己开着的：休息时也安静")
        XCTAssertEqual(CalmReason.current(byHand: false, timer: timer, automatic: true), .automatic)
    }

    /// 自动安静不动桌面，手动和计时才整理
    func testOnlyChosenCalmTidies() {
        XCTAssertTrue(CalmReason.byHand.tidies)
        XCTAssertTrue(CalmReason.timer.tidies)
        XCTAssertFalse(CalmReason.automatic.tidies)
    }

    /// 整理着的时候存档，存的是原来的摆法：这时崩溃或者退出，下次打开东西还在原处。关掉以后也回到原处
    @MainActor
    func testSavingWhileTidiedKeepsOriginalLayout() throws {
        try XCTSkipIf(NSScreen.screens.isEmpty, "没有屏幕，算不出地面")
        let room = Playroom(states: [ToyState(kind: .yarn, inCabinet: false, x: nil, slot: 0)], food: 1, water: 1,
                            treePieces: 3, treeOffset: 333)
        for i in 0..<5 { room.step(now: Double(i) / 60, dt: 1 / 60) }
        guard room.ground.maxX - room.ground.minX > 600 else { throw XCTSkip("地面太窄") }
        let toy = try XCTUnwrap(room.toys.first { $0.kind == .yarn })
        let toyX = toy.pos.x

        room.enterNeatMode()
        room.step(now: 0.1, dt: 1 / 60)
        let tidied = try XCTUnwrap(room.tree.offset)
        XCTAssertNotEqual(tidied, 333, "爬架搬走了")
        XCTAssertTrue(toy.inCabinet, "玩具收起来了")

        var savedTree: CGFloat?, savedToy: ToyState?
        room.withOriginalLayout {
            savedTree = room.tree.offset
            savedToy = room.saveStates().first { $0.kind == .yarn }
        }
        XCTAssertEqual(savedTree, 333)
        XCTAssertEqual(savedToy?.inCabinet, false)
        XCTAssertEqual(try XCTUnwrap(savedToy?.x), Double(toyX), accuracy: 1)
        XCTAssertEqual(room.tree.offset, tidied, "存完还是整理好的样子")

        room.leaveNeatMode()
        XCTAssertFalse(room.neatMode)
        XCTAssertEqual(room.tree.offset, 333)
        XCTAssertFalse(toy.inCabinet)
        XCTAssertEqual(toy.pos.x, toyX, accuracy: 1)
    }

    /// 安静模式里进出全屏小屋、在小屋里关掉安静模式：回到桌面以后，还是最开始的摆法
    @MainActor
    func testFullscreenRoomKeepsOriginalLayoutThroughCalmMode() throws {
        let screen = try XCTUnwrap(NSScreen.screens.first, "没有屏幕")
        let room = Playroom(states: [], food: 1, water: 1, treePieces: 3, treeOffset: 333)
        var t = 0.0
        func frames() { for _ in 0..<5 { t += 1 / 60; room.step(now: t, dt: 1 / 60) } }
        func savedOffset() -> CGFloat? {
            var x: CGFloat?
            room.withOriginalLayout { x = room.tree.offset }
            return x
        }
        defer { Desk.roomFrame = nil; Desk.roomFloorY = nil }
        frames()
        guard room.ground.maxX - room.ground.minX > 600 else { throw XCTSkip("地面太窄") }

        for calmBeforeRoom in [true, false] {
            if calmBeforeRoom { room.enterNeatMode() }
            Desk.roomFrame = screen.frame
            Desk.roomFloorY = screen.frame.minY + 60
            frames()
            XCTAssertTrue(room.isEnlarged)
            XCTAssertEqual(savedOffset(), 333)
            if !calmBeforeRoom { room.enterNeatMode() }
            frames()
            XCTAssertEqual(savedOffset(), 333)
            room.leaveNeatMode()
            frames()
            XCTAssertNotEqual(room.tree.offset, 333, "还在小屋里：均匀排开")
            XCTAssertEqual(savedOffset(), 333)
            Desk.roomFrame = nil
            Desk.roomFloorY = nil
            frames()
            XCTAssertFalse(room.isEnlarged)
            XCTAssertEqual(try XCTUnwrap(room.tree.offset), 333, accuracy: 0.01)
        }
    }
}
