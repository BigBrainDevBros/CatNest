import XCTest
@testable import CatNestLib

/// 网页版和桌面版互相传存档。两边是两种语言写的，所以各自生成存档码，放在 tests/fixtures/ 给对方读：
/// - desktop-save.json：这里的 sample 编码出来的，网页版的 scripts/check-web.mjs 会读它
/// - web-codes.json：网页版的代码生成的，这里来读
/// - legacy-web-codes.json：修好以前的旧网页版生成的，固定不变，不要重新生成
///
/// 改了存档格式以后重新生成：
///   UPDATE_FIXTURES=1 swift test --filter WebSaveTests/testDesktopFixtureIsFresh
///   node scripts/check-web.mjs --update
final class WebSaveTests: XCTestCase {
    private static let fixtures = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("fixtures")

    private struct DesktopFixture: Codable { var code: String }

    /// 网页版看到的样子（scripts/web-fixtures.mjs 的 facts）
    private struct WebFixture: Decodable {
        struct Cat: Decodable {
            var name: String, sex: String, stage: String, traits: [String]
            var bond: Double, mood: Double, fullness: Double, hydration: Double
            var accessory: String?, renamed: Bool, kids: Int, parents: [String]
        }
        struct Dog: Decodable { var name: String, breed: String, traits: [String], bond: Double, walks: Int }
        struct Facts: Decodable {
            var fish: Int, cats: [Cat], dogs: [Dog]
            var snakes: [String], tigers: [String], critters: [String], fishTank: [String]
        }
        var code: String
        var facts: Facts
    }

    private func webFixtures() throws -> [String: WebFixture] {
        let data = try Data(contentsOf: Self.fixtures.appendingPathComponent("web-codes.json"))
        return try JSONDecoder().decode([String: WebFixture].self, from: data)
    }

    private func payload(_ code: String) throws -> String {
        var b64 = String(code.dropFirst(4).prefix { $0 != "." })
            .replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64 += "=" }
        return String(decoding: try XCTUnwrap(Data(base64Encoded: b64)), as: UTF8.self)
    }

    // MARK: - 网页 → 桌面

    /// 每个网页存档码都读得出来，而且宠物的名字、性别、年龄、亲密度都和网页上看到的一样
    func testDesktopReadsEveryWebCode() throws {
        let fixtures = try webFixtures()
        for starter in StarterPet.allCases { XCTAssertNotNil(fixtures["starter \(starter.rawValue)"]) }
        for (key, web) in fixtures {
            let save: SaveData
            do { save = try SaveCodec.decode(web.code) } catch {
                XCTFail("\(key): \(error)")
                continue
            }
            XCTAssertEqual(save.fish, web.facts.fish, key)
            let cats = save.cats ?? []
            XCTAssertEqual(cats.count, web.facts.cats.count, key)
            for (cat, seen) in zip(cats, web.facts.cats) {
                XCTAssertEqual(cat.name, seen.name, key)
                XCTAssertEqual(cat.sex.rawValue, seen.sex, key)
                XCTAssertEqual("\(LifeStage(companionSeconds: max(0, save.companionSeconds - cat.bornAt)))", seen.stage, key)
                XCTAssertEqual((cat.traits ?? []).map(\.rawValue), seen.traits, key)
                XCTAssertGreaterThanOrEqual(seen.traits.count, 2, "\(key): 少于两个性格，桌面版会重新随机")
                XCTAssertEqual(cat.needs.bond, seen.bond, accuracy: 1e-9, key)
                XCTAssertEqual(cat.needs.mood, seen.mood, accuracy: 1e-9, key)
                XCTAssertEqual(cat.needs.fullness, seen.fullness, accuracy: 1e-9, key)
                XCTAssertEqual(cat.needs.hydration, seen.hydration, accuracy: 1e-9, key)
                XCTAssertEqual(cat.equippedAccessory?.rawValue, seen.accessory, key)
                XCTAssertEqual(cat.renamed == true, seen.renamed, key)
                XCTAssertEqual(cat.kids, seen.kids, key)
                XCTAssertEqual(cat.parents ?? [], seen.parents, key)
            }
            let dogs = save.dogs ?? []
            XCTAssertEqual(dogs.map(\.name), web.facts.dogs.map(\.name), key)
            XCTAssertEqual(dogs.map(\.look.breed.rawValue), web.facts.dogs.map(\.breed), key)
            XCTAssertEqual(dogs.map { ($0.traits ?? []).map(\.rawValue) }, web.facts.dogs.map(\.traits), key)
            XCTAssertEqual(dogs.map(\.bond), web.facts.dogs.map(\.bond), key)
            XCTAssertEqual(dogs.map(\.walks), web.facts.dogs.map(\.walks), key)
            XCTAssertEqual((save.snakes ?? []).map { "\($0.name) \($0.species.rawValue)" }, web.facts.snakes, key)
            XCTAssertEqual((save.tigers ?? []).map(\.name), web.facts.tigers, key)
            XCTAssertEqual((save.critters ?? []).map { "\($0.name) \($0.kind.rawValue)" }, web.facts.critters, key)
            // 鱼缸和主题遇到不认识的值会悄悄跳过，不报错，所以要专门比
            XCTAssertEqual((save.aquarium?.creatures ?? []).map(\.species.rawValue), web.facts.fishTank, key)
            if key.hasPrefix("theme ") { XCTAssertEqual(save.activeTheme?.rawValue, String(key.dropFirst(6))) }
        }
    }

    /// fishClock 是"上次发小鱼干时陪伴时钟的读数"。落后太多，桌面版会一口气补发几百条
    func testWebFishClockDoesNotOwePayouts() throws {
        for (key, web) in try webFixtures() {
            let save = try SaveCodec.decode(web.code)
            let behind = save.companionSeconds - (try XCTUnwrap(save.fishClock, key))
            XCTAssertTrue((0...600).contains(behind), "\(key): 落后 \(behind) 秒")
        }
    }

    /// 老系统的日期解码不认识毫秒
    func testWebDatesHaveNoFractions() throws {
        for (key, web) in try webFixtures() {
            XCTAssertNil(try payload(web.code).range(of: #":\d\d\.\d+Z""#, options: .regularExpression), key)
        }
    }

    // MARK: - 桌面 → 网页 → 桌面

    /// 桌面存档在网页上打开又原样传回来：每一项都不变
    func testUntouchedDesktopSaveComesBackIdentical() throws {
        let back = try SaveCodec.decode(try XCTUnwrap(webFixtures()["desktop untouched"]).code)
        XCTAssertEqual(try json(back), try json(Self.sample()))
    }

    /// 读一下存着的桌面存档码是不是还和 sample 一样；格式变了就会失败，提醒重新生成
    func testDesktopFixtureIsFresh() throws {
        let file = Self.fixtures.appendingPathComponent("desktop-save.json")
        let sample = Self.sample()
        // 以后加了新字段，这里会提醒把它也写进 sample
        for (type, value) in [("SaveData", sample as Any), ("CatRecord", sample.cats![0]), ("DogRecord", sample.dogs![0]),
                              ("SnakeRecord", sample.snakes![0]), ("TigerRecord", sample.tigers![0]), ("CritterRecord", sample.critters![0])] {
            for field in Mirror(reflecting: value).children where "\(field.value)" == "nil" {
                XCTFail("\(type).\(field.label ?? "?") 在 sample 里是空的")
            }
        }
        if ProcessInfo.processInfo.environment["UPDATE_FIXTURES"] != nil {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            try (encoder.encode(DesktopFixture(code: SaveCodec.encode(sample))) + Data("\n".utf8)).write(to: file)
        }
        let stored = try JSONDecoder().decode(DesktopFixture.self, from: Data(contentsOf: file))
        XCTAssertEqual(try json(SaveCodec.decode(stored.code)), try json(sample), "用 UPDATE_FIXTURES=1 重新生成")
    }

    private func json(_ save: SaveData) throws -> String {
        String(decoding: try SaveCodec.exportJSON(save), as: UTF8.self)
    }

    /// 一份每一项都有值的桌面存档：三只猫正好是三个成长阶段
    private static func sample() -> SaveData {
        func id(_ n: Int) -> UUID { UUID(uuidString: "11111111-1111-4111-8111-" + String(format: "%012d", n))! }
        let day = Date(timeIntervalSince1970: 1_798_675_200)        // 2026-12-31 00:00 UTC
        let coat = Coat(base: .gray, tabby: true, whiteSpotting: 0.3, pattern: .spotted, eyeColor: .odd, earStyle: .folded, tailStyle: .bobtail)
        let hour = 3600.0, clock = 100 * hour

        var mom = CatRecord(id: id(1), name: "Momo", coat: coat, sex: .female)
        mom.needs = Needs(fullness: 0.4, energy: 0.5, mood: 0.6, bond: 180, hydration: 0.7)
        mom.bornAt = 10 * hour
        mom.feedCount = 12
        mom.lastFedAt = day
        mom.breedReadyAt = 105 * hour
        mom.parents = ["Old", "Gold"]
        mom.parentIDs = [id(90).uuidString, id(91).uuidString]
        mom.traits = [.zen, .independent]
        mom.favToy = ToyKind.box.rawValue
        mom.favPlays = 3
        mom.kids = 4                                                // 比家里的孩子多：有几只送人了
        mom.renamed = true
        mom.quirk = .boxObsessed
        mom.affinities = [id(2).uuidString: 0.75]
        mom.equippedAccessory = .santaSuit
        mom.accessoryBefore = .tinyCrown
        var teen = CatRecord(id: id(2), name: "Teen", coat: coat, sex: .male)
        teen.bornAt = 80 * hour
        teen.traits = [.glutton, .collector]
        teen.kids = 0
        var baby = CatRecord(id: id(3), name: "Baby", coat: coat, sex: .male)
        baby.bornAt = 95 * hour
        baby.parents = ["Momo", "Teen"]
        baby.parentIDs = [id(1).uuidString, id(2).uuidString]
        baby.traits = [.timid, .lively]
        baby.kids = 0

        let dog = DogRecord(id: id(10), name: "Rex", look: DogLook(breed: .husky, color: 2), walkNeed: 0, mood: 0.9, bond: 64, walks: 7,
                            adoptedAt: day, lastWalkAt: day, needs: DogNeeds(fullness: 0.3, energy: 0.4, hygiene: 0.5, play: 0.6, walkNeed: 0),
                            traits: [.protective, .curious], tricks: [.sit, .paw, .rollOver], affinities: [id(1).uuidString: 0.3], treatsFed: 5, brushes: 6)

        var save = SaveData(version: 1, name: mom.name, coat: coat, companionSeconds: clock, adoptedAt: day, feedCount: 12, lastFedAt: day,
                            userHidden: true, toys: ToyKind.allCases.enumerated().map { ToyState(kind: $1, inCabinet: $0 > 1, x: Double($0) * 100.5, slot: $0) },
                            needs: mom.needs, cats: [mom, teen, baby], scale: 3, bowlFood: 0.5, water: 0.6, treats: 2, treatDay: "2026-12-31",
                            fish: 321, fishClock: clock - 200, tutorialDone: true, language: "zh-Hant")
        save.unlockedToys = ["yarn", "laser"]
        save.diary = [DiaryEntry(at: day, text: "旧的"), DiaryEntry(at: day.addingTimeInterval(60), text: "新的")]
        save.departed = [DepartedCat(name: "Star", sex: .female, coat: coat, hours: 50, leftAt: day)]
        save.departCheckAt = 1
        save.feederLevel = 2
        save.feederStock = 3.5
        save.tankLevel = 1
        save.treePieces = 4
        save.treeOffset = -40.5
        save.redeemedPromos = ["promo-2026-01"]
        save.hideInFullscreen = true
        save.dailyBonusDay = "2026-12-31"
        save.dogs = [dog]
        var workflow = WorkflowConfig()
        workflow.appRules = ["com.example.app": .hidden]
        save.workflowConfig = workflow
        save.calmModeManual = true
        save.ghostMode = true
        save.immortalMode = false
        save.soundEnabled = false
        save.soundVolume = 0.25
        save.launchAtLogin = true
        var habits = OwnerHabits()
        habits.recordHour(9)
        save.ownerHabits = habits
        save.unlockedAccessories = ["tinyCrown", "santaSuit"]
        save.unlockedThemes = ["classicWood", "ocean"]
        save.activeTheme = .ocean
        save.unlockedBadges = ["firstPurr"]
        save.wishDay = "2026-12-31"
        save.completedWishes = ["petCat"]
        save.strayNextAt = clock + 100
        save.strayFriend = CatRecord(id: id(4), name: "Stray", coat: coat, sex: .female)
        save.lastSeasonKey = "2026-winter"
        save.dogHouse = DogHouseState(level: 2, offsetX: 12.5)
        save.givenAway = [GivenPet(kind: .dog, dog: dog, givenAt: day, nextVisitAt: day, visits: 1, lastVisitAt: day)]
        save.starter = .dog
        save.snakes = [SnakeRecord(id: id(20), name: "Noodle", species: .greenTree, adoptedAt: day, fullness: 0.2, mood: 0.3, bond: 40, treatsFed: 5, sheds: 6)]
        save.aquarium = AquariumState(level: 3, offsetX: 7.5, creatures: [AquaCreature(id: id(30), name: "Wave", species: .orca, adoptedAt: day, meals: 9)])
        save.tigers = [TigerRecord(id: id(40), name: "Tora", adoptedAt: day, fullness: 0.2, mood: 0.3, bond: 40, treatsFed: 5)]
        save.critters = [CritterRecord(id: id(50), kind: .bird, name: "Kiwi", look: 3, adoptedAt: day, fullness: 0.2, mood: 0.3, bond: 40, treatsFed: 5)]
        save.renameCards = 2
        save.neatFocus = true
        save.petHomes = ["catHouse": PetHomeState(offsetX: -120.5, level: 2), "branch3": PetHomeState(offsetX: 4, level: 1)]
        save.tucked = ["tree"]
        save.petCalls = false
        save.tidyMode = true
        save.holidayGift = "xmas2026"
        save.ownedDecor = ["fireplace"]
        save.hiddenDecor = ["fireplace"]
        save.sitters = [id(1).uuidString: day.addingTimeInterval(86400)]
        return save
    }
}
