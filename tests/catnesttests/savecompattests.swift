import XCTest
@testable import CatNestLib

/// 猫的状态（Needs）和老存档兼容：升级以后猫不能丢、数值不能乱
final class SaveCompatTests: XCTestCase {
    private func decode(_ json: String) throws -> SaveData {
        try SaveCodec.importJSON(Data(json.utf8))
    }

    /// 最早的单猫存档：只有几个必填字段和旧的 needs，没有 cats、商店、狗
    func testOldestSingleCatSaveStillLoads() throws {
        let save = try decode("""
        {"version": 1, "name": "Mochi", "companionSeconds": 3600, "adoptedAt": "2026-09-01T08:00:00Z",
         "feedCount": 12, "userHidden": false,
         "needs": {"fullness": 0.5, "energy": 0.4, "mood": 0.7, "bond": 35}}
        """)
        XCTAssertEqual(save.name, "Mochi")
        XCTAssertEqual(save.feedCount, 12)
        XCTAssertEqual(save.companionSeconds, 3600)
        XCTAssertNil(save.cats, "老存档没有 cats，交给启动时迁移")
        XCTAssertNil(save.dogs)
        XCTAssertEqual(save.needs?.bond, 35)
        XCTAssertEqual(save.needs?.hydration, 0.8, "老存档没有水分，用默认值")
    }

    /// 存档里出现以后版本才有的字段：现在的版本照样能读，不会当成坏存档
    func testUnknownFutureFieldsAreIgnored() throws {
        let save = try decode("""
        {"version": 9, "name": "Tofu", "companionSeconds": 1, "adoptedAt": "2026-12-01T00:00:00Z",
         "feedCount": 0, "userHidden": true, "somethingFromTheFuture": {"x": 1}}
        """)
        XCTAssertEqual(save.version, 9)
        XCTAssertTrue(save.userHidden)
    }

    /// 小家的位置：老存档没有就是 nil；新存档能读回来
    func testPetHomesLoadAndOldSavesHaveNone() throws {
        XCTAssertNil(try decode("{}").petHomes)
        let save = try decode("""
        {"petHomes": {"catHouse": {"offsetX": -120.5}, "terrarium": {}}}
        """)
        XCTAssertEqual(save.petHomes?["catHouse"]?.offsetX, -120.5)
        XCTAssertNotNil(save.petHomes?["terrarium"])
        XCTAssertNil(save.petHomes?["terrarium"]?.offsetX)
    }

    /// 小老虎：老存档没有就是 nil；新存档能读回来
    func testTigersLoadAndOldSavesHaveNone() throws {
        XCTAssertNil(try decode("{}").tigers)
        let save = try decode("""
        {"tigers": [{"id": "6F9619FF-8B86-D011-B42D-00CF4FC964FF", "name": "Tora", "adoptedAt": "2026-12-21T00:00:00Z"}]}
        """)
        XCTAssertEqual(save.tigers?.first?.name, "Tora")
        XCTAssertNil(save.tigers?.first?.fullness)
    }

    func testCrittersLoadAndOldSavesHaveNone() throws {
        XCTAssertNil(try decode("{}").critters)
        let save = try decode("""
        {"critters": [{"id": "6F9619FF-8B86-D011-B42D-00CF4FC964FF", "kind": "hamster", "name": "Nut", "look": 1, "adoptedAt": "2026-12-22T00:00:00Z"}]}
        """)
        XCTAssertEqual(save.critters?.first?.kind, .hamster)
        XCTAssertNil(save.critters?.first?.fullness)
    }

    func testRenameCardsLoadAndOldSavesHaveNone() throws {
        XCTAssertNil(try decode("{}").renameCards)
        XCTAssertEqual(try decode(#"{"renameCards": 3}"#).renameCards, 3)
    }

    func testHomeLevelsGiftAndDecorLoadAndOldSavesHaveNone() throws {
        let old = try decode("{}")
        XCTAssertNil(old.holidayGift)
        XCTAssertNil(old.ownedDecor)
        XCTAssertNil(old.hiddenDecor)
        let save = try decode("""
        {"petHomes": {"playhouse": {"level": 2}, "catHouse": {"offsetX": 5}}, "holidayGift": "xmas2026",
         "ownedDecor": ["fireplace"], "hiddenDecor": ["fireplace"]}
        """)
        XCTAssertEqual(save.petHomes?["playhouse"]?.level, 2)
        XCTAssertNil(save.petHomes?["catHouse"]?.level, "以前的小家没有级数，当 1 级")
        XCTAssertEqual(save.holidayGift, "xmas2026")
        XCTAssertEqual(save.ownedDecor, ["fireplace"])
        XCTAssertEqual(save.hiddenDecor, ["fireplace"])
    }

    /// 换回旧版本时可能遇到不认识的主题：用默认的，不能把整个存档当成坏的
    func testUnknownThemeDoesNotBreakTheSave() throws {
        let save = try decode(#"{"name": "Tofu", "activeTheme": "fromTheFuture"}"#)
        XCTAssertNil(save.activeTheme)
        XCTAssertEqual(save.name, "Tofu")
    }

    func testTuckedLoadsAndOldSavesHaveNone() throws {
        XCTAssertNil(try decode("{}").tucked)
        XCTAssertEqual(try decode(#"{"tucked": ["tree", "home-catHouse"]}"#).tucked, ["tree", "home-catHouse"])
    }

    /// 整理模式、安静模式、学习时整洁合并成一个：以前开着前两个里的任何一个，现在就是开着安静模式
    func testOldTidyAndCalmBecomeOneMode() throws {
        XCTAssertNil(try decode("{}").calmModeManual)
        XCTAssertEqual(try decode(#"{"calmModeManual": true}"#).calmModeManual, true)
        XCTAssertEqual(try decode(#"{"tidyMode": true}"#).calmModeManual, true)
        XCTAssertEqual(try decode(#"{"tidyMode": true, "calmModeManual": false}"#).calmModeManual, true)
        XCTAssertEqual(try decode(#"{"tidyMode": false, "calmModeManual": true}"#).calmModeManual, true)
        XCTAssertNotEqual(try decode(#"{"tidyMode": false, "calmModeManual": false}"#).calmModeManual, true)
        XCTAssertNil(try decode(#"{"neatFocus": true}"#).calmModeManual, "这个开关只管学习的时候，不会一直开着")
    }

    /// 网页版的存档带着 tidyMode 和 neatFocus：别的东西都不丢；再导出就只剩合并后的一项，关掉以后不会又自己打开
    func testWebSaveMigratesOnceAndKeepsTheRest() throws {
        let web = """
        {"version": 1, "name": "Mochi", "fish": 88, "tidyMode": true, "neatFocus": false, "treeOffset": 321.5,
         "petHomes": {"catHouse": {"level": 1, "offsetX": 12}}, "tucked": ["tree"]}
        """
        var save = try decode(web)
        XCTAssertEqual(save.fish, 88)
        XCTAssertEqual(save.treeOffset, 321.5)
        XCTAssertEqual(save.petHomes?["catHouse"]?.offsetX, 12)
        XCTAssertEqual(save.tucked, ["tree"])
        XCTAssertEqual(try SaveCodec.decode(try SaveCodec.encode(save)).calmModeManual, true)

        save.calmModeManual = nil
        let json = String(decoding: try SaveCodec.exportJSON(save), as: UTF8.self)
        XCTAssertFalse(json.contains("tidyMode"))
        XCTAssertFalse(json.contains("neatFocus"))
        XCTAssertNil(try decode(json).calmModeManual)
    }

    /// 缺字段也不报错：名字、日期这些都给默认值
    func testMissingRequiredFieldsGetDefaults() throws {
        let save = try decode("{}")
        XCTAssertEqual(save.version, 1)
        XCTAssertFalse(save.name.isEmpty)
        XCTAssertEqual(save.feedCount, 0)
        XCTAssertFalse(save.userHidden)
    }

    /// 导出再导入，猫、狗、小鱼干都还在
    func testExportImportKeepsEverything() throws {
        var save = SaveData.newCat()
        save.fish = 77
        save.treats = 2
        save.language = "zh-Hans"
        let back = try SaveCodec.importJSON(try SaveCodec.exportJSON(save))
        XCTAssertEqual(back.name, save.name)
        XCTAssertEqual(back.cats?.count, save.cats?.count)
        XCTAssertEqual(back.fish, 77)
        XCTAssertEqual(back.treats, 2)
        XCTAssertEqual(back.language, "zh-Hans")
    }

    // MARK: - Needs

    func testNeedsNeverPunishTheOwner() {
        var n = Needs()
        n.tick(dt: 48 * 3600, pace: .idle)          // 两天没开
        XCTAssertEqual(n.fullness, 0.1, accuracy: 1e-9, "饱食度有下限")
        XCTAssertEqual(n.hydration, 0.1, accuracy: 1e-9, "水分有下限")
        XCTAssertGreaterThanOrEqual(n.mood, 0.3, "饿着心情也只到 0.3")
        XCTAssertGreaterThanOrEqual(n.energy, 0)
    }

    func testMoodSettlesToNormalWhenFed() {
        var n = Needs(fullness: 1, energy: 0.5, mood: 1, bond: 0, hydration: 1)
        n.tick(dt: 3 * 3600, pace: .idle)
        XCTAssertEqual(n.mood, 0.45, accuracy: 1e-6, "吃饱喝足时心情回到普通，不会更低")
    }

    func testSleepRestoresEnergy() {
        var n = Needs(fullness: 1, energy: 0, mood: 0.6, bond: 0, hydration: 1)
        n.tick(dt: 8 * 60, pace: .sleeping)
        XCTAssertEqual(n.energy, 1, accuracy: 1e-9)
    }

    func testBondLevels() {
        var n = Needs()
        XCTAssertEqual(n.level, 0)
        XCTAssertFalse(n.addBond(9.9))
        XCTAssertTrue(n.addBond(0.1), "满 10 点升到 1 级")
        XCTAssertEqual(n.level, 1)
        XCTAssertEqual(n.levelProgress, 0, accuracy: 1e-9)
        _ = n.addBond(1000)
        XCTAssertEqual(n.level, Needs.levelThresholds.count)
        XCTAssertEqual(n.levelProgress, 1)
        XCTAssertNil(n.nextUnlock)
    }
}
