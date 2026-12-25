import XCTest
@testable import CatNestLib

/// 开局选第一只动物、没有猫时的规则
final class StarterTests: XCTestCase {
    private func roll() -> StarterRoll {
        var i = 0
        return StarterRoll.random {
            i += 1
            return "Pet\(i)"
        }
    }

    func testRollGivesEveryPetADifferentName() {
        let r = roll()
        let names = [r.catName, r.dogName, r.snake.name] + r.fishNames
        XCTAssertEqual(Set(names).count, names.count)
        XCTAssertEqual(r.fishNames.count, 2)
        XCTAssertTrue(r.petName(.aquarium).contains(r.fishNames[0]))
    }

    func testApplyCatStarter() {
        var save = SaveData.newCat()
        let r = roll()
        StarterSetup.apply(.cat, roll: r, to: &save, clock: 42)
        XCTAssertEqual(save.starter, .cat)
        XCTAssertEqual(save.cats?.count, 1)
        XCTAssertEqual(save.cats?.first?.name, r.catName)
        XCTAssertEqual(save.cats?.first?.bornAt, 42)
        XCTAssertNil(save.dogs)
        XCTAssertNil(save.snakes)
        XCTAssertNil(save.aquarium)
    }

    func testApplyNonCatStartersLeaveNoCat() {
        let r = roll()
        var dog = SaveData.newCat()
        StarterSetup.apply(.dog, roll: r, to: &dog, clock: 0)
        XCTAssertEqual(dog.starter, .dog)
        XCTAssertEqual(dog.cats?.count, 0)              // 空列表，不是 nil：不会被当成老存档
        XCTAssertEqual(dog.dogs?.first?.name, r.dogName)
        XCTAssertEqual(dog.dogs?.first?.look, r.dogLook)

        var snake = SaveData.newCat()
        StarterSetup.apply(.snake, roll: r, to: &snake, clock: 0)
        XCTAssertEqual(snake.starter, .snake)
        XCTAssertEqual(snake.cats?.count, 0)
        XCTAssertEqual(snake.snakes?.first?.name, r.snake.name)

        var tank = SaveData.newCat()
        StarterSetup.apply(.aquarium, roll: r, to: &tank, clock: 0)
        XCTAssertEqual(tank.starter, .aquarium)
        XCTAssertEqual(tank.cats?.count, 0)
        XCTAssertEqual(tank.aquarium?.creatures.map(\.name), r.fishNames)
    }

    func testOnlyRealLegacySavesGetACatMigrated() {
        var old = SaveData.newCat()
        old.cats = nil
        XCTAssertTrue(StarterSetup.shouldMigrateLegacyCat(old, awaitingStarter: false))
        XCTAssertFalse(StarterSetup.shouldMigrateLegacyCat(old, awaitingStarter: true))   // 全新存档在等你选
        var noCats = SaveData.newCat()
        noCats.cats = []
        XCTAssertFalse(StarterSetup.shouldMigrateLegacyCat(noCats, awaitingStarter: false))
    }

    func testStarterSurvivesSaveRoundTrip() throws {
        var save = SaveData.newCat()
        StarterSetup.apply(.dog, roll: roll(), to: &save, clock: 0)
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        let back = try dec.decode(SaveData.self, from: enc.encode(save))
        XCTAssertEqual(back.starter, .dog)
        XCTAssertEqual(back.cats?.count, 0)
        XCTAssertFalse(StarterSetup.shouldMigrateLegacyCat(back, awaitingStarter: false))
    }

    func testOldSaveWithoutStarterStillDecodes() throws {
        let json = #"{"version":1,"name":"Mochi","companionSeconds":10,"userHidden":false,"feedCount":0}"#
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        let save = try dec.decode(SaveData.self, from: Data(json.utf8))
        XCTAssertNil(save.starter)
        XCTAssertTrue(StarterSetup.shouldMigrateLegacyCat(save, awaitingStarter: false))
    }

    func testScratchStoreNeverWrites() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("catnest-starter-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = SaveStore(folder: dir)
        store.isScratch = true
        store.save(SaveData.newCat())
        store.flush()
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.fileURL.path))
        store.isScratch = false
        store.save(SaveData.newCat())
        store.flush()
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.fileURL.path))
    }

    func testLastPetOfAnyKindCannotBeGivenAway() {
        // 只有一只猫、没有别的：不能送
        XCTAssertEqual(GiveAwayRules.catBlock(isStray: false, isVisitor: false, residentCats: 1, otherPets: 0), .onlyPet)
        // 一只猫 + 一只狗：猫可以送，狗也可以送
        XCTAssertNil(GiveAwayRules.catBlock(isStray: false, isVisitor: false, residentCats: 1, otherPets: 1))
        XCTAssertNil(GiveAwayRules.dogBlock(isVisitor: false, isOut: false, residentPets: 2))
        // 只剩一只狗：不能送
        XCTAssertEqual(GiveAwayRules.dogBlock(isVisitor: false, isOut: false, residentPets: 1), .onlyPet)
        XCTAssertEqual(StarterSetup.residentCount(cats: 0, dogs: 1, snakes: 1, fish: 2), 4)
    }

    func testTutorialForNonCatStartersPointsAtThePet() {
        for kind in [StarterPet.dog, .snake, .aquarium] {
            let steps = TutorialStep.all(starter: kind, petName: "Bean")
            XCTAssertGreaterThanOrEqual(steps.count, 3)
            XCTAssertEqual(steps[0].target, .pet)
            XCTAssertTrue(steps[0].body.contains("Bean"))
            XCTAssertFalse(steps.contains { $0.target == .cat }, "\(kind) tutorial should not point at a cat")
        }
        XCTAssertEqual(TutorialStep.all(starter: .cat, petName: "Bean").count, TutorialStep.all(catName: "Bean").count)
    }

    func testStarterIconsDraw() {
        let base = Palette(coat: Coat(base: .orange, tabby: false, whiteSpotting: 0))
        XCTAssertNotNil(StarterArt.snake(base: base))
        XCTAssertNotNil(StarterArt.tank(base: base))
        XCTAssertNotNil(StarterArt.cat(coat: .random()))
    }
}

/// 全屏小屋：天色、颜色、地面
@MainActor
final class FullscreenRoomTests: XCTestCase {
    func testSkyPhaseFollowsTheClock() {
        XCTAssertEqual(SkyPhase.at(hour: 6, minute: 0), .dawn)
        XCTAssertEqual(SkyPhase.at(hour: 12, minute: 0), .day)
        XCTAssertEqual(SkyPhase.at(hour: 18, minute: 0), .sunset)
        XCTAssertEqual(SkyPhase.at(hour: 23, minute: 0), .night)
        XCTAssertEqual(SkyPhase.at(hour: 2, minute: 30), .night)
        XCTAssertEqual(SkyPhase.at(hour: 4, minute: 59), .night)
        XCTAssertEqual(SkyPhase.at(hour: 5, minute: 0), .dawn)
    }

    func testThemeAndTimeChangeTheColors() {
        let day = RoomColors.make(theme: .classicWood, phase: .day)
        let night = RoomColors.make(theme: .classicWood, phase: .night)
        XCTAssertNotEqual(day.skyTop, night.skyTop)
        XCTAssertEqual(day.wall, night.wall)
        let lantern = RoomColors.make(theme: .nightLantern, phase: .day)
        XCTAssertNotEqual(day.wall, lantern.wall)
        XCTAssertEqual(mixHex(0x000000, 0xFFFFFF, 0.5), 0x808080)
        XCTAssertEqual(mixHex(0x102030, 0xFFFFFF, 0), 0x102030)
    }

    func testRoomViewOnlyRedrawsWhenTheSkyMoves() {
        let v = RoomView(frame: NSRect(x: 0, y: 0, width: 800, height: 500))
        let cal = Calendar.current
        v.fixedDate = cal.date(bySettingHour: 23, minute: 1, second: 0, of: Date())
        XCTAssertTrue(v.refreshSky())
        XCTAssertEqual(v.phase, .night)
        v.fixedDate = cal.date(bySettingHour: 23, minute: 4, second: 0, of: Date())
        XCTAssertFalse(v.refreshSky())          // 同一个 10 分钟里：不重画
        v.fixedDate = cal.date(bySettingHour: 7, minute: 30, second: 0, of: Date())
        XCTAssertTrue(v.refreshSky())
        XCTAssertEqual(v.phase, .day)
    }

    func testRoomFloorSpansTheWholeScreen() throws {
        let screen = try XCTUnwrap(NSScreen.screens.first)
        defer { Desk.roomFrame = nil }
        Desk.roomFrame = screen.frame
        let t = Terrain.of(screen)
        XCTAssertEqual(t.floorY, screen.visibleFrame.minY)
        XCTAssertEqual(t.minX, screen.visibleFrame.minX)
        XCTAssertEqual(t.maxX, screen.visibleFrame.maxX)
        XCTAssertNil(t.dock)
    }

    /// Mac 的全屏空间：没有 Dock，地板自己定高度；带刘海时小屋比屏幕矮一条
    func testNativeRoomUsesItsOwnFloor() throws {
        let screen = try XCTUnwrap(NSScreen.screens.first)
        defer { Desk.roomFrame = nil; Desk.roomFloorY = nil }
        var r = screen.frame
        r.size.height -= 32
        Desk.roomFrame = r
        Desk.roomFloorY = r.minY + 72
        let t = Terrain.of(screen)
        XCTAssertEqual(t.floorY, screen.frame.minY + 72)
        XCTAssertEqual(t.maxX - t.minX, r.width)
        XCTAssertNil(t.dock)
    }

    func testWindowsUnderTheRoomAreHidden() {
        defer { Desk.roomFrame = nil }
        let inside = WindowInfo(id: 1, ownerPID: 9, layer: 0, alpha: 1, isOnScreen: true, frame: CGRect(x: 100, y: 100, width: 300, height: 200))
        let outside = WindowInfo(id: 2, ownerPID: 9, layer: 0, alpha: 1, isOnScreen: true, frame: CGRect(x: 3000, y: 100, width: 300, height: 200))
        Desk.roomFrame = nil
        XCTAssertEqual(Desk.hidingRoomWindows([inside, outside]).count, 2)
        Desk.roomFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        XCTAssertEqual(Desk.hidingRoomWindows([inside, outside]).map(\.id), [2])
    }
}

/// 一起玩：摇鼠标叫醒
final class PlayGestureTests: XCTestCase {
    func testShakeNeedsFourQuickTurns() {
        var s = ShakeDetector()
        var t = 0.0
        var fired = false
        // 左右来回晃：每段 60 点
        for i in 0..<40 {
            let x = CGFloat((i / 4) % 2 == 0 ? (i % 4) * 20 : (4 - i % 4) * 20)
            t += 0.04
            if s.feed(x: x, now: t) { fired = true; break }
        }
        XCTAssertTrue(fired)
    }

    func testSlowOrTinyMovesDoNotWake() {
        var s = ShakeDetector()
        // 慢慢地来回挪：每次掉头隔 1 秒，凑不齐
        var t = 0.0
        for i in 0..<60 {
            let x = CGFloat((i / 10) % 2 == 0 ? (i % 10) * 6 : (10 - i % 10) * 6)
            t += 0.1
            XCTAssertFalse(s.feed(x: x, now: t))
        }
        // 很小地抖：每段只有 6 点，不算
        var tiny = ShakeDetector()
        for i in 0..<40 {
            XCTAssertFalse(tiny.feed(x: CGFloat(i % 2) * 6, now: Double(i) * 0.03))
        }
    }

    func testPlayStateStartsQuiet() {
        let p = PlayState()
        XCTAssertEqual(p.mode, .none)
        XCTAssertNil(p.timer)
        XCTAssertNil(p.wakeWatch)
        XCTAssertFalse(p.photoBusy)
    }
}
