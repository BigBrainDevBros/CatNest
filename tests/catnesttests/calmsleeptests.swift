import XCTest
@testable import CatNestLib
#if canImport(AppKit)
import AppKit

/// 真的摆出一屋子宠物，把时间往前推：安静模式里全都睡觉；"整理"摆房子、收玩具，宠物照常醒着
@MainActor
final class CalmSleepTests: XCTestCase {
    private var app: AppDelegate!
    private var now = CACurrentMediaTime()

    override func setUp() async throws {
        try XCTSkipIf(NSScreen.screens.isEmpty, "没有屏幕，算不出地面")
        app = AppDelegate(options: LaunchOptions())
        app.store.isScratch = true                  // 不写任何存档
        app.save = SaveData.newCat()
        app.records = (0..<3).map { CatRecord(name: "Cat\($0)", coat: .random(), sex: .female) }
        app.save.dogs = (0..<2).map { DogRecord(name: "Dog\($0)", look: DogLook(breed: .husky, color: 0)) }
        app.save.snakes = [SnakeRecord(name: "Noodle", species: .ballPython)]
        app.save.tigers = [TigerRecord(name: "Tora"), TigerRecord(name: "Rory")]
        app.save.critters = [CritterRecord(kind: .bird, name: "Kiwi", look: 1), CritterRecord(kind: .hamster, name: "Nut", look: 3)]
        app.room = Playroom(states: [ToyState(kind: .yarn, inCabinet: false, x: nil, slot: 0)], food: 1, water: 1,
                            treePieces: 3, treeOffset: 333)
        app.loop = GameLoop(room: app.room)
        app.records.forEach { app.loop.add(app.makeCat($0)) }
        app.setupDogs()
        app.setupSnakes()
        app.setupTigers()
        app.setupCritters()
        run(5)
        guard app.room.ground.maxX - app.room.ground.minX > 600 else { throw XCTSkip("地面太窄") }
    }

    override func tearDown() async throws { app = nil }

    private func run(_ seconds: Double) {
        for _ in 0..<Int(seconds * 20) {
            now += 0.05
            app.room.step(now: now, dt: 0.05)
            app.cats.forEach { $0.step(now: now, dt: 0.05) }
        }
    }

    private var awake: [String] {
        var list: [String] = []
        for c in app.cats where c.activity != .sleeping { list.append("\(c.name) \(c.activity)") }
        for d in app.dogs where d.act != .sleep && d.act != .inHouse { list.append("\(d.name) \(d.act)") }
        for s in app.room.snakes where s.act != .sleep { list.append("\(s.name) \(s.act)") }
        for t in app.room.tigers where t.act != .sleep { list.append("\(t.name) \(t.act)") }
        for c in app.room.critters where c.act != .sleep { list.append("\(c.name) \(c.act)") }
        return list
    }

    func testEveryPetSleepsInCalmMode() {
        app.room.enterNeatMode()
        run(90)                                     // 走回自己的位置
        var seen: [String: Int] = [:]
        for _ in 0..<120 {
            run(2)
            awake.forEach { seen[$0, default: 0] += 1 }
        }
        // 猫会起来吃喝，睡完一觉换下一觉也可能正好看到一眼
        let total = seen.values.reduce(0, +)
        XCTAssertLessThan(total, 120 * 10 / 20, "\(seen)")
        app.room.leaveNeatMode()
        run(30)
        XCTAssertFalse(awake.isEmpty, "关掉以后会醒")
    }

    func testTidyUpKeepsTheNewLayoutAndPetsAwake() throws {
        let room: Playroom = app.room
        let toy = try XCTUnwrap(room.toys.first { $0.kind == .yarn })
        room.tidyUp()
        run(60)
        XCTAssertTrue(toy.inCabinet)
        XCTAssertFalse(room.neatMode)
        XCTAssertFalse(awake.isEmpty)
        let tidied = try XCTUnwrap(room.tree.offset)
        XCTAssertNotEqual(tidied, 333)
        for hangs in [true, false] {
            let spans = room.homes.filter { $0.kind.hangs == hangs }.map(\.frame).sorted { $0.minX < $1.minX }
            for (a, b) in zip(spans, spans.dropFirst()) where !hangs || b.minX > a.minX {
                XCTAssertLessThanOrEqual(a.maxX, b.minX + 1, "没有叠在一起")
            }
        }
        var saved: CGFloat?
        room.withOriginalLayout { saved = room.tree.offset }
        XCTAssertEqual(saved, tidied, "存的是整理好的样子")
    }

    /// 安静模式里点整理：关掉以后也留着整理好的样子
    func testTidyUpDuringCalmModeStays() throws {
        let room: Playroom = app.room
        room.enterNeatMode()
        run(1)
        room.tidyUp()
        let tidied = try XCTUnwrap(room.tree.offset)
        room.leaveNeatMode()
        run(30)
        XCTAssertEqual(try XCTUnwrap(room.tree.offset), tidied, accuracy: 0.01)
        XCTAssertTrue(try XCTUnwrap(room.toys.first { $0.kind == .yarn }).inCabinet)
    }

    func testMenuHasTidyButton() {
        XCTAssertTrue(app.menuTree().contains { $0.symbol == "wand.and.stars" })
    }
}
#endif
