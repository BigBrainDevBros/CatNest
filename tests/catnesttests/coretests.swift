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
            frontmostBundleID: "com.apple.Safari",
            runningBundleIDs: ["us.zoom.xos"],
            hasFullscreen: false,
            hour: 14,
            config: cfg,
            manualCalm: false
        )
        XCTAssertEqual(meeting.context, .meeting)
        XCTAssertEqual(meeting.mode, .calm)

        cfg.appRules["com.apple.Safari"] = .hidden
        let ruleOverride = WorkflowMonitor.evaluate(
            frontmostBundleID: "com.apple.Safari",
            runningBundleIDs: ["us.zoom.xos"],
            hasFullscreen: false,
            hour: 14,
            config: cfg,
            manualCalm: false
        )
        XCTAssertEqual(ruleOverride.context, .focus)
        XCTAssertEqual(ruleOverride.mode, .hidden)

        let manual = WorkflowMonitor.evaluate(
            frontmostBundleID: "com.apple.Safari",
            runningBundleIDs: [],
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
        let code = try SaveCodec.encode(save)
        XCTAssertTrue(code.hasPrefix("CN1:"))

        let decoded = try SaveCodec.decode(code)
        XCTAssertEqual(decoded.name, save.name)
        XCTAssertEqual(decoded.fish, 420)
        XCTAssertEqual(decoded.immortalMode, true)

        let tampered = String(code.dropLast(1)) + (code.last == "a" ? "b" : "a")
        XCTAssertThrowsError(try SaveCodec.decode(tampered)) { err in
            XCTAssertEqual(err as? SaveCodecError, .checksumMismatch)
        }
        XCTAssertThrowsError(try SaveCodec.decode("BAD:123.456")) { err in
            XCTAssertEqual(err as? SaveCodecError, .invalidFormat)
        }
    }
}
