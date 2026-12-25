import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// 改名卡：每只猫第一次改名免费，之后每改一次用掉一张。狗、蛇、老虎本来就随便改，不用卡
enum RenameCard {
    static let price = 50

    /// 能不能改：没改过（免费），或者手里有卡
    static func canRename(renamed: Bool, cards: Int) -> Bool { !renamed || cards > 0 }

    /// 改完还剩几张：第一次免费，不扣
    static func cardsLeft(renamed: Bool, cards: Int) -> Int { renamed ? max(0, cards - 1) : cards }

    /// 一张小名牌：左边猫爪印，右边两行字
    static func draw() -> PixelGrid {
        var g = PixelGrid(width: 20, height: 15)
        var p = Part()
        p.rect(2, 2, 17, 12, .bubbleShine)
        p.rect(2, 11, 17, 12, .fishOrange)
        p.rect(4, 5, 6, 6, .yarnDark)           // 爪印：肉垫 + 三个脚趾
        p.rect(4, 8, 4, 8, .yarnDark)
        p.rect(6, 8, 6, 8, .yarnDark)
        p.rect(5, 9, 5, 9, .yarnDark)
        p.rect(9, 8, 15, 8, .yarnDark)
        p.rect(9, 5, 13, 5, .goldLight)
        g.stamp(p, outline: .full)
        return g
    }
}

extension AppDelegate {
    var renameCards: Int { save.renameCards ?? 0 }

    func renameCardShopItem(icon: CGImage?) -> ShopItem {
        ShopItem(id: .renameCard, icon: icon,
                 name: L10n.tr("Rename Card", "改名卡", "改名卡"),
                 detail: L10n.tr("Rename a cat again.\nThe first time is free", "改过名的猫还能再改\n第一次改名不用卡", "改過名的貓還能再改\n第一次改名不用卡"),
                 levelText: renameCards > 0 ? "×\(renameCards)" : nil,
                 price: RenameCard.price,
                 buttonTitle: L10n.tr("Buy", "买", "買"),
                 available: true)
    }

    /// 买一张（钱在 buy(_:) 里扣）
    func buyRenameCard() {
        save.renameCards = renameCards + 1
        writeDiary(L10n.tr("Bought a rename card", "买了一张改名卡", "買了一張改名卡"))
    }
}
