import XCTest
@testable import CatNestLib

/// 商店的分类标签：每样东西都有地方放，"全部"和标签的顺序一致
@MainActor
final class ShopTabTests: XCTestCase {
    private func item(_ id: ShopItem.ID, hidden: Bool = false) -> ShopItem {
        ShopItem(id: id, name: id.rawValue, detail: "", price: 10, buttonTitle: "", available: true, hidden: hidden)
    }

    private func view(hiding: Set<ShopItem.ID> = []) -> ShopPanelView {
        let v = ShopPanelView(frame: NSRect(origin: .zero, size: ShopPanelView.size))
        v.info = ShopInfo(fish: 0, items: ShopItem.ID.allCases.map { item($0, hidden: hiding.contains($0)) })
        return v
    }

    func testEveryItemIsInExactlyOneSpecificTab() {
        let v = view()
        var seen: [ShopItem.ID] = []
        for cat in ShopItem.Category.allCases where cat != .all {
            v.select(cat)
            XCTAssertFalse(v.shown.isEmpty, "\(cat) 是空的")
            seen += v.shown.map(\.id)
        }
        XCTAssertEqual(seen, ShopItem.ID.allCases, "每样东西只出现一次，而且和“全部”的顺序一样")
    }

    func testAllShowsEachItemOnce() {
        let v = view()
        XCTAssertEqual(v.activeCategory, .all)
        XCTAssertEqual(v.shown.map(\.id), ShopItem.ID.allCases)
    }

    func testItemsSitWithTheirPet() {
        XCTAssertEqual(ShopItem.ID.renameCard.category, .cats)
        XCTAssertEqual(ShopItem.ID.dogBed.category, .dogs)
        XCTAssertEqual(ShopItem.ID.branch.category, .smallPets)
        XCTAssertEqual(ShopItem.ID.aquaOrca.category, .fishTank)
        XCTAssertEqual(ShopItem.ID.playhouse.category, .toys)
    }

    /// 还没有鱼缸：水生动物藏着，但鱼缸本身在这一栏卖，所以不会空
    func testFishTankTabSellsTheTankFirst() {
        let v = view(hiding: [.aquaGoldfish, .aquaClownfish, .aquaJellyfish, .aquaAxolotl, .aquaTurtle, .aquaOrca])
        v.select(.fishTank)
        XCTAssertEqual(v.shown.map(\.id), [.aquarium])
    }

    func testSwitchingTabGoesBackToFirstPage() {
        let v = view()
        v.select(.smallPets)
        XCTAssertEqual(v.pageCount, 2)
        XCTAssertEqual(v.page, 0)
    }

    /// 三种语言的字都放得下：左右至少各留 6pt（描边占 3pt）
    func testTabTitlesFitInEveryLanguage() {
        let names = ShopItem.Category.allCases.map(\.names)
        for titles in [names.map(\.en), names.map(\.hans), names.map(\.hant)] {
            let widths = ShopPanelView.tabWidths(titles)
            for (title, w) in zip(titles, widths) {
                let text = NSAttributedString(string: title, attributes: [.font: InfoPanelView.font(11.5, .bold)]).size().width
                XCTAssertGreaterThanOrEqual(w - text, 12, title)
            }
            let total = widths.reduce(0, +) + 4 * CGFloat(widths.count - 1)
            XCTAssertLessThanOrEqual(total, ShopPanelView.size.width - 36)
        }
    }
}
