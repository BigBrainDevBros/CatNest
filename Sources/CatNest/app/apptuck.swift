#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif

// 单个隐藏的开关（规则在 DeskThing.swift）：右键宠物面板上的"隐藏"，右键物件弹出的小菜单，猫爪菜单里的"全部显示"
extension AppDelegate {
    func setupTuck() {
        room.tucked = Set(save.tucked ?? [])
        room.onThingRightClick = { [unowned self] thing, rect in self.openThingMenu(thing, near: rect) }
    }

    /// 流浪猫、做客的宠物、正在外面散步的狗不能单独藏：它们自己会走
    func canTuck(_ g: any PlayGuest) -> Bool {
        if let cat = g as? CatController { return ownCats.contains { $0 === cat } && !cat.isLeaving }
        if let dog = g as? Dog { return !dog.isVisitor && !dog.isOut }
        return true
    }

    func tuck(_ g: any PlayGuest) {
        guard canTuck(g) else { return }
        g.prepareToHide(CACurrentMediaTime())
        room.tucked.insert(g.guestID.uuidString)
        tuckChanged()
    }

    func tuck(_ thing: DeskThing) {
        let now = CACurrentMediaTime()
        if thing == .tree {                         // 在爬架上的猫自己跳下来，正要上去的别去了
            for c in cats {
                if c.inCondo { c.leaveCondo(now) }
                if c.treeGoal != nil || c.pendingTreeWalk { c.dropPlans() }
            }
        }
        room.tucked.insert(thing.key)
        tuckChanged()
    }

    func showAllTucked() {
        room.tucked.removeAll()
        if save.userHidden { setUserHidden(false) }
        tuckChanged()
    }

    /// 买了 / 升级了藏着的东西：放出来给你看
    func untuck(_ thing: DeskThing) {
        guard room.tucked.remove(thing.key) != nil else { return }
        tuckChanged()
    }

    private func tuckChanged() {
        save.tucked = room.tucked.isEmpty ? nil : room.tucked.sorted()
        loop.requestFrame()
        room.requestFrame()
        statusBar.refresh()
        persist()
    }

    /// 猫爪菜单里的"全部显示"；没有藏着的就不出现
    func showAllMenuAction() -> MenuAction? {
        let n = room.tuckedCount
        guard n > 0 else { return nil }
        return MenuAction(title: L10n.tr("Show Everything (\(n) hidden)", "全部显示（藏了 \(n) 个）", "全部顯示（藏了 \(n) 個）"), symbol: "eye") { [unowned self] in
            self.showAllTucked()
        }
    }

    /// 右键物件：小菜单
    func openThingMenu(_ thing: DeskThing, near rect: CGRect) {
        infoPanel.close()
        shop.close()
        var list = [MenuAction(title: L10n.tr("Hide \(thing.displayName)", "隐藏\(thing.displayName)", "隱藏\(thing.displayName)"), symbol: "eye.slash") { [unowned self] in
            self.tuck(thing)
        }]
        let shopItem = MenuAction(title: L10n.tr("Upgrade in the Shop…", "去商店升级…", "去商店升級…"), symbol: "cart") { [unowned self] in self.openShop(near: rect) }
        switch thing {
        case .tree:
            list.append(MenuAction(title: L10n.tr("Take Down the Cat Tree…", "拆掉猫爬架…", "拆掉貓爬架…"), symbol: "trash") { [unowned self] in self.removeCatTree() })
        case .aquarium:
            list.append(MenuAction(title: L10n.tr("Fish Tank Panel…", "鱼缸面板…", "魚缸面板…"), symbol: "info.circle") { [unowned self] in self.openAquariumPanel(near: rect) })
        case .dogHouse, .home:
            list.append(shopItem)
        case .cabinet, .bowl, .fountain, .treats, .toy:
            list.append(MenuAction(title: L10n.tr("Info Panel…", "信息面板…", "資訊面板…"), symbol: "info.circle") { [unowned self] in self.showPanel(for: self.cats.first, near: rect) })
        }
        if let all = showAllMenuAction() { list += [.separator, all] }
        statusBar.popUp(list)
    }
}
