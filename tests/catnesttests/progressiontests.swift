// tests/catnesttests/progressiontests.swift — Progressiontests implementation.

import XCTest
@testable import CatNestLib

final class ProgressionTests: XCTestCase {
    func testGenetics20InheritanceAndSummary() {
        let a = Coat(base: .orange, tabby: true, whiteSpotting: 0.2, pattern: .calico, eyeColor: .emerald, earStyle: .folded, tailStyle: .fluffy)
        let b = Coat(base: .black, tabby: false, whiteSpotting: 0.4, pattern: .tuxedo, eyeColor: .sky, earStyle: .pointed, tailStyle: .standard)
        let child = Coat.inherit(a, b)
        XCTAssertTrue([CoatPattern.calico, .tuxedo].contains(child.effectivePattern))
        XCTAssertTrue([EyeColor.emerald, .sky].contains(child.eyeColor ?? .standard))
        XCTAssertFalse(child.summary.isEmpty)
    }

    func testDailyWishPlannerDeterminism() {
        let w1 = DailyWishPlanner.wishes(forDay: "2026-12-07")
        let w2 = DailyWishPlanner.wishes(forDay: "2026-12-07")
        XCTAssertEqual(w1, w2)
        XCTAssertEqual(w1.count, 2)
        XCTAssertNotEqual(w1[0], w1[1])
        // Deterministic FNV-1a hash must produce identical values across process launches
        XCTAssertEqual(DailyWishPlanner.stableHash("2026-12-08"), DailyWishPlanner.stableHash("2026-12-08"))
        XCTAssertNotEqual(DailyWishPlanner.stableHash("2026-12-08"), DailyWishPlanner.stableHash("2026-12-09"))
        XCTAssertEqual(DailyWishPlanner.allCompletedBonusFish, 25)
    }

    func testSpriteBookLRUCacheBound() {
        let artist = CatArtist(coat: .random(), dims: LifeStage.adult.dims)
        let book = SpriteBook(artist: artist)
        for pose in Pose.allCases {
            for frame in 0..<8 {
                for closed in [false, true] {
                    _ = book.sprite(SpriteKey(pose: pose, frame: frame, eyesClosed: closed, facingLeft: false))
                }
            }
        }
        XCTAssertLessThanOrEqual(book.cacheCount, SpriteBook.maxCacheEntries)
    }

    func testDeskSeasonMappingAndGreetings() {
        XCTAssertEqual(DeskSeason.from(month: 4), .spring)
        XCTAssertEqual(DeskSeason.from(month: 7), .summer)
        XCTAssertEqual(DeskSeason.from(month: 10), .autumn)
        XCTAssertEqual(DeskSeason.from(month: 12), .winter)
        XCTAssertEqual(DeskSeason.from(month: 1), .winter)
        for s in DeskSeason.allCases {
            XCTAssertFalse(s.displayName.isEmpty)
            XCTAssertFalse(s.diaryGreeting.isEmpty)
        }
        let info = DeskSeason.currentKey()
        XCTAssertTrue(info.key.hasSuffix("-\(info.season.rawValue)"))
    }

    func testAccessoryRenderingAcrossAllItems() {
        let coat = Coat(base: .orange, tabby: false, whiteSpotting: 0)
        let plainGrid = CatArtist(coat: coat, dims: LifeStage.adult.dims).draw(SpriteKey(pose: .sit))
        for acc in Accessory.allCases {
            let accGrid = CatArtist(coat: coat, dims: LifeStage.adult.dims, accessory: acc).draw(SpriteKey(pose: .sit))
            var foundAccessoryInk = false
            for y in 0..<accGrid.height {
                for x in 0..<accGrid.width {
                    let ink = accGrid[x, y]
                    if ink == .accessoryPrimary || ink == .accessoryAccent {
                        foundAccessoryInk = true
                    }
                }
            }
            XCTAssertTrue(foundAccessoryInk, "Accessory \(acc.rawValue) should draw visible pixels")
            XCTAssertNotNil(plainGrid.boundingBox)
            XCTAssertNotNil(accGrid.boundingBox)
        }
    }

    func testRoomThemePalettesAreDistinct() {
        let book = ToyArtBook()
        var woodColors = Set<String>()
        for theme in RoomTheme.allCases {
            book.apply(theme: theme)
            XCTAssertEqual(book.activeTheme, theme)
            let c = book.palette.color(.wood).bytes
            woodColors.insert("\(c.0)-\(c.1)-\(c.2)")
        }
        XCTAssertEqual(woodColors.count, RoomTheme.allCases.count)
    }
}
