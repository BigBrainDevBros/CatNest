import XCTest
@testable import CatNestLib
#if canImport(AppKit)
import AppKit
#endif

/// 菜单图标、商店里的新商品、小屋装饰
final class MenuTests: XCTestCase {
    func testIconCandidatesStartWithTheNameAndEndWithASafeOne() {
        XCTAssertEqual(MenuIcon.candidates("fish").first, "fish")
        XCTAssertEqual(MenuIcon.candidates("fish").last, MenuIcon.last)
        XCTAssertEqual(MenuIcon.candidates("cart"), ["cart", MenuIcon.last])
    }

    #if canImport(AppKit)
    /// 菜单里写到的每个图标，在这台 Mac 上都找得到，不会空着
    func testEveryMenuSymbolResolves() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let files = try XCTUnwrap(FileManager.default.enumerator(at: root.appendingPathComponent("Sources/CatNest"), includingPropertiesForKeys: nil))
        let patterns = [#"symbol: "([a-z0-9.]+)""#, #"\.group\(L10n\.tr\([^)]*\), "([a-z0-9.]+)""#].map { try! NSRegularExpression(pattern: $0) }
        var names = Set<String>()
        for case let url as URL in files where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            for re in patterns {
                for m in re.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                    names.insert(String(text[Range(m.range(at: 1), in: text)!]))
                }
            }
        }
        XCTAssertGreaterThan(names.count, 15)
        for name in names {
            let found = MenuIcon.candidates(name).dropLast().contains { NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil }
            XCTAssertTrue(found, "找不到图标 \(name)")
        }
    }
    #endif

    /// 单独隐藏：每样东西在存档里的名字都不一样
    func testDeskThingKeysAreUnique() {
        var all: [DeskThing] = [.tree, .dogHouse, .aquarium, .cabinet, .bowl, .fountain, .treats]
        all += PetHomeKind.allCases.map { .home($0) }
        all += ToyKind.allCases.map { .toy($0) }
        XCTAssertEqual(Set(all.map(\.key)).count, all.count)
    }

    func testUpgradingShowsTheRightThing() {
        XCTAssertEqual(ShopItem.ID.feeder.thing, .bowl)
        XCTAssertEqual(ShopItem.ID.catHouse.thing, .home(.catHouse))
        XCTAssertNil(ShopItem.ID.renameCard.thing)
    }

    /// 面板上那排按钮：不重叠，正好排满
    func testErrandButtonsFillTheRow() {
        let row = ErrandRow(x: 18, y: 0, width: 252)
        let rects = PetErrand.allCases.map(row.rect)
        XCTAssertEqual(rects.first!.minX, 18, accuracy: 0.001)
        XCTAssertEqual(rects.last!.maxX, 270, accuracy: 0.001)
        for i in 1..<rects.count { XCTAssertEqual(rects[i].minX - rects[i - 1].maxX, 5, accuracy: 0.001) }
    }

    func testCreators() {
        XCTAssertEqual(Creators.names, ["Luffy", "Even"])
    }

    /// 每种小家、每样装饰在商店里都有一张卡片，名字对得上
    func testShopHasEveryHomeAndDecor() {
        XCTAssertEqual(Set(ShopItem.ID.allCases.compactMap(\.home)), Set(PetHomeKind.allCases.filter { !$0.isBranch }))     // 三根树枝共用一张卡片
        XCTAssertEqual(Set(ShopItem.ID.allCases.compactMap(\.decor)), Set(RoomDecor.allCases))
        XCTAssertNil(ShopItem.ID.feeder.home)
        XCTAssertNil(ShopItem.ID.dogHouse.decor)
    }

    func testDecorShownSkipsHiddenAndUnknown() {
        XCTAssertEqual(RoomDecor.shown(owned: nil, hidden: nil), [])
        XCTAssertEqual(RoomDecor.shown(owned: ["fireplace", "gallery", "fromTheFuture"], hidden: ["gallery"]), [.fireplace])
    }

    func testDecorArtIsNotEmptyAndHasAPrice() {
        for d in RoomDecor.allCases {
            XCTAssertNotNil(d.draw().boundingBox)
            XCTAssertGreaterThan(d.price, 0)
        }
    }

    /// 每个主题都有自己的颜色和墙纸
    func testThemesAreDistinct() {
        let walls = RoomTheme.allCases.map { RoomColors.make(theme: $0, phase: .day).wall }
        XCTAssertEqual(Set(walls).count, RoomTheme.allCases.count)
        for t in RoomTheme.allCases { XCTAssertEqual(t.paletteOverrides.count, 9, t.rawValue) }
    }
}
