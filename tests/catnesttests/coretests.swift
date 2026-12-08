import XCTest
@testable import CatNestLib

final class CoreTests: XCTestCase {
    func testPromoStoreRedemption() {
        let salt = "testsalt"
        let code = "HELLO2026"
        let digest = PromoStore.digestHex(salt: salt, normalizedCode: code)
        let entries = [
            PromoStore.Entry(id: "p1", salt: salt, digestHex: digest, fishReward: 100, treatReward: 2)
        ]

        XCTAssertEqual(PromoStore.redeem("   ", alreadyRedeemed: [], entries: entries), .empty)
        XCTAssertEqual(PromoStore.redeem("wrong", alreadyRedeemed: [], entries: entries), .invalid)
        XCTAssertEqual(
            PromoStore.redeem(" hello2026 ", alreadyRedeemed: [], entries: entries),
            .redeemed(id: "p1", fishReward: 100, treatReward: 2)
        )
        XCTAssertEqual(
            PromoStore.redeem("HELLO2026", alreadyRedeemed: ["p1"], entries: entries),
            .alreadyRedeemed
        )
    }

    func testPromoRedemptionPersistenceAndDuplicatePrevention() throws {
        let salt = "persistsalt"
        let code = "SAMPLE7777"
        let digest = PromoStore.digestHex(salt: salt, normalizedCode: code)
        let entries = [
            PromoStore.Entry(id: "promo-test-7777", salt: salt, digestHex: digest, fishReward: 7777, treatReward: 0)
        ]

        var save = SaveData.newCat()
        save.fish = 50
        let first = PromoStore.redeem("  sample7777  ", alreadyRedeemed: Set(save.redeemedPromos ?? []), entries: entries)
        guard case .redeemed(let id, let fishReward, let treatReward) = first else {
            return XCTFail("Expected successful promo redemption, got \(first)")
        }
        XCTAssertEqual(id, "promo-test-7777")
        XCTAssertEqual(fishReward, 7777)
        XCTAssertEqual(treatReward, 0)

        var redeemed = save.redeemedPromos ?? []
        redeemed.append(id)
        save.redeemedPromos = redeemed
        save.fish = (save.fish ?? 0) + fishReward

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let encoded = try encoder.encode(save)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let reloaded = try decoder.decode(SaveData.self, from: encoded)
        XCTAssertEqual(reloaded.fish, 7827)
        XCTAssertEqual(reloaded.redeemedPromos, ["promo-test-7777"])

        let second = PromoStore.redeem("SAMPLE7777", alreadyRedeemed: Set(reloaded.redeemedPromos ?? []), entries: entries)
        XCTAssertEqual(second, .alreadyRedeemed)
    }

    func testNeedsTickAndBondLevels() {
        var needs = Needs()
        XCTAssertEqual(needs.level, 0)
        XCTAssertEqual(needs.levelProgress, 0, accuracy: 0.001)

        XCTAssertTrue(needs.addBond(10))
        XCTAssertEqual(needs.level, 1)
        XCTAssertFalse(needs.addBond(5))
        XCTAssertEqual(needs.level, 1)
        XCTAssertTrue(needs.addBond(15))
        XCTAssertEqual(needs.level, 2)

        needs.fullness = 0.11
        needs.hydration = 0.11
        needs.tick(dt: 10000, pace: .idle)
        XCTAssertEqual(needs.fullness, 0.1, accuracy: 0.0001)
        XCTAssertEqual(needs.hydration, 0.1, accuracy: 0.0001)

        needs.mood = 0.9
        needs.cheer(0.5)
        XCTAssertEqual(needs.mood, 1.0, accuracy: 0.0001)
    }

    func testCoatAndTraitInheritance() {
        let a = Coat(base: .orange, tabby: true, whiteSpotting: 0.2)
        let b = Coat(base: .black, tabby: false, whiteSpotting: 0.6)
        for _ in 0..<20 {
            let child = Coat.inherit(a, b)
            XCTAssertGreaterThanOrEqual(child.whiteSpotting, 0)
            XCTAssertLessThanOrEqual(child.whiteSpotting, 1)
        }

        let inherited = Trait.inherit([.playful, .clingy], [.sleepy, .lively])
        XCTAssertEqual(inherited.count, 2)
        XCTAssertEqual(Set(inherited).count, 2)
    }

    func testSaveDataLegacyDecoding() throws {
        let legacyJSON = """
        {
          "version": 1,
          "name": "Mochi",
          "coat": { "base": "orange", "tabby": true, "whiteSpotting": 0.25 },
          "companionSeconds": 3600,
          "adoptedAt": "2026-12-01T00:00:00Z",
          "feedCount": 3,
          "userHidden": false
        }
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let data = try decoder.decode(SaveData.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(data.name, "Mochi")
        XCTAssertEqual(data.coat.base, .orange)
        XCTAssertEqual(data.companionSeconds, 3600, accuracy: 0.001)
        XCTAssertNil(data.cats)
        XCTAssertNil(data.hideInFullscreen)
    }

    func testTerrainWalkRangeAndLandingX() {
        let dock = CGRect(x: 200, y: 0, width: 600, height: 60)
        let terrain = Terrain(floorY: 0, minX: 0, maxX: 1200, dock: dock)
        XCTAssertEqual(terrain.groundY, 60)
        let range = terrain.walkRange(halfWidth: 30)
        XCTAssertEqual(range.lowerBound, 209, accuracy: 0.01)
        XCTAssertEqual(range.upperBound, 791, accuracy: 0.01)

        let clampedLeft = terrain.landingX(near: 0, halfWidth: 30)
        XCTAssertGreaterThanOrEqual(clampedLeft, range.lowerBound)
        let clampedRight = terrain.landingX(near: 1200, halfWidth: 30)
        XCTAssertLessThanOrEqual(clampedRight, range.upperBound)

        let narrowDock = CGRect(x: 500, y: 0, width: 10, height: 60)
        let narrow = Terrain(floorY: 0, minX: 0, maxX: 1200, dock: narrowDock)
        let narrowRange = narrow.walkRange(halfWidth: 30)
        XCTAssertEqual(narrowRange.lowerBound, narrowRange.upperBound, accuracy: 0.01)
    }

    func testLocalizationSystemResolution() {
        XCTAssertEqual(L10n.resolveSystemLanguage(preferredLanguages: ["en-US"]), .en)
        XCTAssertEqual(L10n.resolveSystemLanguage(preferredLanguages: ["zh-Hans-CN"]), .zhHans)
        XCTAssertEqual(L10n.resolveSystemLanguage(preferredLanguages: ["zh-Hant-TW"]), .zhHant)
        XCTAssertEqual(L10n.resolveSystemLanguage(preferredLanguages: ["zh-HK"]), .zhHant)
        XCTAssertEqual(L10n.resolveSystemLanguage(preferredLanguages: ["fr-FR"]), .en)
    }

    func testWorkflowMonitorEvaluation() {
        var cfg = WorkflowConfig()
        cfg.quietAction = .calm
        cfg.quietHoursEnabled = true
        cfg.quietStartHour = 23
        cfg.quietEndHour = 7

        XCTAssertTrue(WorkflowMonitor.isQuietHour(23, start: 23, end: 7))
        XCTAssertTrue(WorkflowMonitor.isQuietHour(2, start: 23, end: 7))
        XCTAssertFalse(WorkflowMonitor.isQuietHour(14, start: 23, end: 7))

        let meeting = WorkflowMonitor.evaluate(
            frontmostBundleID: "us.zoom.xos",
            hasFullscreen: false,
            hour: 14,
            config: cfg,
            manualCalm: false
        )
        XCTAssertEqual(meeting.context, .meeting)
        XCTAssertEqual(meeting.mode, .calm)

        // 会议软件只是开着、你在用别的 App：不算在开会
        let backgroundTeams = WorkflowMonitor.evaluate(
            frontmostBundleID: "com.apple.Safari",
            hasFullscreen: false,
            hour: 14,
            config: cfg,
            manualCalm: false
        )
        XCTAssertEqual(backgroundTeams.mode, .normal)

        // 全屏：只有前台是游戏才算打游戏
        let fullscreenBrowser = WorkflowMonitor.evaluate(
            frontmostBundleID: "com.apple.Safari",
            hasFullscreen: true,
            hour: 14,
            config: cfg,
            manualCalm: false
        )
        XCTAssertEqual(fullscreenBrowser.mode, .normal)
        let fullscreenGame = WorkflowMonitor.evaluate(
            frontmostBundleID: "com.example.game",
            frontmostIsGame: true,
            hasFullscreen: true,
            hour: 14,
            config: cfg,
            manualCalm: false
        )
        XCTAssertEqual(fullscreenGame.context, .gaming)

        cfg.appRules["com.apple.Safari"] = .hidden
        let ruleOverride = WorkflowMonitor.evaluate(
            frontmostBundleID: "com.apple.Safari",
            hasFullscreen: false,
            hour: 14,
            config: cfg,
            manualCalm: false
        )
        XCTAssertEqual(ruleOverride.context, .focus)
        XCTAssertEqual(ruleOverride.mode, .hidden)

        let manual = WorkflowMonitor.evaluate(
            frontmostBundleID: "com.apple.Safari",
            hasFullscreen: false,
            hour: 14,
            config: cfg,
            manualCalm: true
        )
        XCTAssertEqual(manual.mode, .calm)
    }

    func testSaveCodecRoundTripAndTamperDetection() throws {
        var save = SaveData.newCat()
        save.fish = 420
        save.immortalMode = true
        save.soundEnabled = false
        save.ghostMode = true
        let code = try SaveCodec.encode(save)
        XCTAssertTrue(code.hasPrefix("CN1:"))

        let decoded = try SaveCodec.decode(code)
        XCTAssertEqual(decoded.name, save.name)
        XCTAssertEqual(decoded.fish, 420)
        XCTAssertEqual(decoded.immortalMode, true)
        XCTAssertEqual(decoded.ghostMode, true)

        let tampered = String(code.dropLast(1)) + (code.last == "a" ? "b" : "a")
        XCTAssertThrowsError(try SaveCodec.decode(tampered)) { err in
            XCTAssertEqual(err as? SaveCodecError, .checksumMismatch)
        }
        XCTAssertThrowsError(try SaveCodec.decode("BAD:123.456")) { err in
            XCTAssertEqual(err as? SaveCodecError, .invalidFormat)
        }
    }

    func testUpdateVersionCompareAndParse() {
        XCTAssertTrue(AppVersion.isNewer("0.6.4", than: "0.6.3"))
        XCTAssertTrue(AppVersion.isNewer("v0.6.10", than: "0.6.9"))
        XCTAssertTrue(AppVersion.isNewer("0.7", than: "0.6.9"))
        XCTAssertFalse(AppVersion.isNewer("0.6.3", than: "0.6.3"))
        XCTAssertFalse(AppVersion.isNewer("0.6.3", than: "0.6.10"))

        let json = """
        {"tag_name": "v0.6.4", "html_url": "https://github.com/BigBrainDevBros/CatNest/releases/tag/v0.6.4",
         "assets": [{"name": "CatNest-0.6.4.zip", "browser_download_url": "https://example.com/CatNest-0.6.4.zip"},
                    {"name": "CatNest.zip", "browser_download_url": "https://example.com/CatNest.zip"}]}
        """
        let r = UpdateRelease.parse(Data(json.utf8))
        XCTAssertEqual(r?.version, "0.6.4")
        XCTAssertEqual(r?.zipURL.absoluteString, "https://example.com/CatNest.zip")
        XCTAssertNil(UpdateRelease.parse(Data("{\"tag_name\": \"v1\", \"assets\": []}".utf8)))
    }

    /// 近亲不生小猫：父母和孩子、兄弟姐妹（同父或同母）都算；没血缘的、流浪猫不算
    func testKinship() {
        let mom = CatRecord(name: "团子", coat: .random(), sex: .female)
        let dad = CatRecord(name: "年糕", coat: .random(), sex: .male)
        var kid1 = CatRecord(name: "芝麻", coat: .random(), sex: .male)
        kid1.parents = [mom.name, dad.name]                         // 老存档：只有名字
        var kid2 = CatRecord(name: "豆包", coat: .random(), sex: .female)
        kid2.parents = [mom.name, dad.name]
        kid2.parentIDs = [mom.id.uuidString, dad.id.uuidString]     // 新存档：名字和 id 都有
        var kid3 = CatRecord(name: "奶茶", coat: .random(), sex: .female)
        kid3.parents = ["别的名字", "也不对"]
        kid3.parentIDs = [mom.id.uuidString, dad.id.uuidString]     // 名字对不上，靠 id 也认得出
        let stray = CatRecord(name: "流浪", coat: .random(), sex: .male)
        var halfSib = CatRecord(name: "可乐", coat: .random(), sex: .male)
        halfSib.parentIDs = [mom.id.uuidString, stray.id.uuidString]

        XCTAssertTrue(Kinship.related(mom, kid1))
        XCTAssertTrue(Kinship.related(kid1, dad))
        XCTAssertTrue(Kinship.related(mom, kid2))
        XCTAssertTrue(Kinship.related(dad, kid3))
        XCTAssertTrue(Kinship.related(kid1, kid2))                  // 名字和 id 混着记，也认得出是兄妹
        XCTAssertTrue(Kinship.related(kid2, halfSib))               // 同一个妈妈
        XCTAssertFalse(Kinship.related(mom, dad))
        XCTAssertFalse(Kinship.related(kid2, stray))
        XCTAssertFalse(Kinship.related(dad, halfSib))

        // 每一对最多 2 只：团子和年糕一起生了 3 个记录里的孩子（芝麻、豆包、奶茶），团子和流浪猫生了 1 个
        let all = [mom, dad, kid1, kid2, kid3, stray, halfSib]
        XCTAssertEqual(Kinship.kittens(of: mom, and: dad, among: all), 3)
        XCTAssertEqual(Kinship.kittens(of: dad, and: mom, among: all), 3)
        XCTAssertEqual(Kinship.kittens(of: mom, and: stray, among: all), 1)
        XCTAssertEqual(Kinship.kittens(of: dad, and: stray, among: all), 0)
    }

    func testFocusSessionLifecycleAndCompletion() {
        var session = FocusSession()
        XCTAssertFalse(session.isActive)
        XCTAssertNil(session.remainingLabel)

        session.start(minutes: 25)
        XCTAssertTrue(session.isActive)
        XCTAssertEqual(session.remainingSeconds, 1500, accuracy: 0.01)
        XCTAssertNotNil(session.remainingLabel)

        XCTAssertFalse(session.tick(dt: 600))
        XCTAssertEqual(session.remainingSeconds, 900, accuracy: 0.01)
        XCTAssertTrue(session.tick(dt: 900))
        XCTAssertFalse(session.isActive)
        XCTAssertEqual(session.completedCount, 1)

        session.start(minutes: 10)
        session.stop()
        XCTAssertFalse(session.isActive)
        XCTAssertEqual(session.remainingSeconds, 0, accuracy: 0.01)
    }
}
