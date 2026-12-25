#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

// 小屋的主题和装饰：买、换、收起来。样子在 Themes.swift 和 RoomDecor.swift
extension AppDelegate {
    // MARK: - 主题

    func ownsTheme(_ t: RoomTheme) -> Bool { t.price == 0 || (save.unlockedThemes ?? []).contains(t.rawValue) }

    /// 换主题；还没买就先买（钱不够什么都不做）
    func buyOrSelectTheme(_ theme: RoomTheme) {
        if !ownsTheme(theme) {
            guard (save.fish ?? 0) >= theme.price else { return }
            addFish(-theme.price)
            save.unlockedThemes = (save.unlockedThemes ?? []) + [theme.rawValue]
            awardBadge(.themeDesigner)
        }
        save.activeTheme = theme
        room.applyTheme(theme)
        fullscreenRoom?.apply(theme: theme)
        shopIconCache.removeAll()
        shop.refreshIfVisible()
        statusBar.refresh()
        persist()
    }

    /// 菜单：所有主题。没买的后面写着价钱，点了先问一下
    func themeMenu() -> [MenuAction] {
        let fish = save.fish ?? 0
        return RoomTheme.allCases.map { t in
            let owned = ownsTheme(t)
            let title = owned ? t.displayName : L10n.tr("\(t.displayName) (\(t.price) fish)", "\(t.displayName)（\(t.price) 小鱼干）", "\(t.displayName)（\(t.price) 小魚乾）")
            return MenuAction(title: title, checked: (save.activeTheme ?? .classicWood) == t, enabled: owned || fish >= t.price,
                              symbol: "paintpalette") { [unowned self] in
                if !self.ownsTheme(t) {
                    guard self.confirm(title: L10n.tr("Buy the \(t.displayName) theme?", "买\(t.displayName)主题吗？", "買\(t.displayName)主題嗎？"),
                                       message: L10n.tr("It costs \(t.price) fish treats. It changes the furniture and the Fullscreen Room.",
                                                        "要 \(t.price) 条小鱼干。家具和全屏小屋都会换成这个样子。",
                                                        "要 \(t.price) 條小魚乾。家具和全螢幕小屋都會換成這個樣子。"),
                                       ok: L10n.tr("Buy", "买", "買"), cancel: L10n.tr("Not Now", "先不买", "先不買")) else { return }
                }
                self.buyOrSelectTheme(t)
            }
        }
    }

    // MARK: - 装饰

    var shownDecor: Set<RoomDecor> { RoomDecor.shown(owned: save.ownedDecor, hidden: save.hiddenDecor) }

    func decorShopItem(_ d: RoomDecor, id: ShopItem.ID, icon: CGImage?) -> ShopItem {
        let owned = (save.ownedDecor ?? []).contains(d.rawValue)
        return ShopItem(id: id, icon: icon, name: d.displayName,
                        detail: L10n.tr("For the Fullscreen Room\nHide it from the menu any time", "摆在全屏小屋里\n菜单里可以收起来", "擺在全螢幕小屋裡\n選單裡可以收起來"),
                        levelText: nil, price: owned ? nil : d.price,
                        buttonTitle: owned ? L10n.tr("Owned", "已经有了", "已經有了") : L10n.tr("Buy", "买", "買"), available: !owned)
    }

    /// 扣小鱼干在 buy(_:) 里
    func buyDecor(_ d: RoomDecor) {
        save.ownedDecor = (save.ownedDecor ?? []) + [d.rawValue]
        writeDiary(L10n.tr("Got a new room decoration: \(d.displayName)", "小屋添了新装饰：\(d.displayName)", "小屋添了新裝飾：\(d.displayName)"))
        fullscreenRoom?.apply(decor: shownDecor)
        statusBar.refresh()
    }

    /// 菜单：买了的装饰，打勾 = 摆出来
    func decorMenu() -> [MenuAction] {
        let owned = Set((save.ownedDecor ?? []).compactMap(RoomDecor.init))
        guard !owned.isEmpty else {
            return [MenuAction(title: L10n.tr("Get decorations in the shop…", "去商店买装饰…", "去商店買裝飾…"), symbol: "cart") { [unowned self] in self.openShop(near: nil) }]
        }
        return RoomDecor.allCases.filter(owned.contains).map { d in
            MenuAction(title: d.displayName, checked: shownDecor.contains(d), symbol: "sparkles") { [unowned self] in
                var hidden = self.save.hiddenDecor ?? []
                if let i = hidden.firstIndex(of: d.rawValue) { hidden.remove(at: i) } else { hidden.append(d.rawValue) }
                self.save.hiddenDecor = hidden.isEmpty ? nil : hidden
                self.fullscreenRoom?.apply(decor: self.shownDecor)
                self.statusBar.refresh()
                self.persist()
            }
        }
    }
}
