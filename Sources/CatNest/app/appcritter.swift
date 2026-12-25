#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// AppDelegate 里和小鸟、仓鼠有关的东西（扩展里不能加新的存储属性）
@MainActor
final class CritterKeeper {
    var panel: SnakePanelController?        // 和蛇共用一样的小卡片：喂零食、摸摸、改名
    var panelID: UUID?
    var nextLook: [CritterKind: Int] = [:]  // 商店里下一只是什么颜色
    var registered = false
}

/// 养小鸟和仓鼠：商店里领养、喂零食、改名、存档。它们本身在 Critter.swift，样子在 CritterArt.swift
extension AppDelegate {

    func setupCritters() {
        if !critterKeeper.registered {
            critterKeeper.registered = true
            // 猫会好奇地来看它们，偶尔追两步
            room.attractionSources.append { [weak room] in
                room?.critters.flatMap { $0.attractions } ?? []
            }
        }
        let panel = SnakePanelController()
        panel.infoProvider = { [unowned self] in self.critterPanelInfo() }
        panel.onFeed = { [unowned self] in
            if let c = self.panelCritter { self.feedCritter(c) }
        }
        panel.onErrand = { [unowned self] e in self.run(e, for: self.panelCritter) }
        panel.onPet = { [unowned self] in self.panelCritter?.pet() }
        panel.onRename = { [unowned self] in
            if let c = self.panelCritter { self.renameCritter(c) }
        }
        critterKeeper.panel = panel
        room.critters = (save.critters ?? []).map(makeCritter)
    }

    private func makeCritter(_ r: CritterRecord) -> Critter {
        let c = Critter(record: r, room: room)
        c.onClick = { c in c.pet() }
        c.onRightClick = { [unowned self] c in
            self.infoPanel.close()
            self.shop.close()
            self.dogPanel.close()
            self.snakeKeeper.panel?.close()
            self.tigerKeeper.panel?.close()
            self.critterKeeper.panelID = c.id
            self.critterKeeper.panel?.show(near: c.spriteFrame)
        }
        return c
    }

    /// 存档前：把桌面上的小动物写回 save.critters
    func syncCritterRecords() {
        guard let room, critterKeeper.registered else { return }
        let list = room.critters.map(\.record)
        if !(list.isEmpty && save.critters == nil) { save.critters = list }
    }

    // MARK: - 领养

    private func ownedCritters(_ kind: CritterKind) -> [Critter] { room.critters.filter { $0.kind == kind } }

    private func nextLook(_ kind: CritterKind) -> Int {
        if let l = critterKeeper.nextLook[kind] { return l }
        let l = CritterLook.suggest(owned: ownedCritters(kind).map(\.look))
        critterKeeper.nextLook[kind] = l
        return l
    }

    func adoptCritter(_ kind: CritterKind) {
        guard let price = CritterRules.price(kind, owned: ownedCritters(kind).count), (save.fish ?? 0) >= price else { return }
        addFish(-price)
        let r = CritterRecord(kind: kind, name: freshSnakeName(), look: nextLook(kind))
        room.critters.append(makeCritter(r))
        critterKeeper.nextLook[kind] = nil
        let look = CritterLook.name(kind, r.look)
        switch kind {
        case .bird:
            writeDiary(L10n.tr("You adopted a little \(look) bird: \(r.name)", "你领养了一只\(look)的小鸟：\(r.name)", "你領養了一隻\(look)的小鳥：\(r.name)"))
        case .hamster:
            writeDiary(L10n.tr("You adopted a \(look) hamster: \(r.name)", "你领养了一只\(look)的仓鼠：\(r.name)", "你領養了一隻\(look)的倉鼠：\(r.name)"))
        }
        Log.debug("领养了\(kind.displayName) \(r.name)（\(look)）")
        statusBar.refresh()
        persist()
        room.requestFrame()
    }

    /// 商店里的"领养小鸟 / 仓鼠"卡片
    func critterShopItem(_ kind: CritterKind) -> ShopItem {
        let owned = ownedCritters(kind).count
        let price = CritterRules.price(kind, owned: owned)
        let look = nextLook(kind), lookName = CritterLook.name(kind, look)
        // 商店开着时每秒刷新一次：图标画一次就记住
        let iconKey = "critter-\(kind.rawValue)-\(look)"
        let icon = shopIconCache[iconKey] ?? CritterArtBook(kind: kind, look: look, base: room.art.palette).portrait()
        if let icon { shopIconCache[iconKey] = icon }
        let name: String, detail: String
        switch kind {
        case .bird:
            name = L10n.tr("Adopt a Bird", "领养小鸟", "領養小鳥")
            detail = L10n.tr("This one: \(lookName)\nFlies & sings. Free hanging cage!", "这一只：\(lookName)\n会飞会唱，送吊笼和树枝", "這一隻：\(lookName)\n會飛會唱，送吊籠和樹枝")
        case .hamster:
            name = L10n.tr("Adopt a Hamster", "领养仓鼠", "領養倉鼠")
            detail = L10n.tr("This one: \(lookName)\nLoves its wheel. Free cage!", "这一只：\(lookName)\n爱跑轮，送一个小笼子", "這一隻：\(lookName)\n愛跑輪，送一個小籠子")
        }
        return ShopItem(id: kind == .bird ? .bird : .hamster, icon: icon, name: name,
                        detail: price == nil
                            ? L10n.tr("You already have \(owned)", "已经有 \(owned) 只了", "已經有 \(owned) 隻了") : detail,
                        levelText: "\(owned)/\(CritterRules.maxEach)",
                        price: price,
                        buttonTitle: price == nil ? L10n.tr("Home is full", "家里满了", "家裡滿了") : L10n.tr("Adopt", "领养", "領養"),
                        available: price != nil)
    }

    // MARK: - 照顾

    private func feedCritter(_ c: Critter) {
        guard c.feedTreat() else { return }             // 吃饱了：不要
        addFish(1)
        awardDailyCareBonusIfNeeded()
        completeWish(.pamperPet)
        writeDiary(L10n.tr("Gave \(c.name) some seeds", "喂了\(c.name)几颗瓜子", "餵了\(c.name)幾顆瓜子"),
                   key: "critter-treat-\(c.id)", every: 1800)
        persist()
    }

    private func renameCritter(_ c: Critter) {
        let typed = askText(
            title: L10n.tr("Rename \(c.name)", "给 \(c.name) 改名", "給 \(c.name) 改名"),
            message: L10n.tr("Up to 12 characters.", "最多 8 个字。", "最多 8 個字。"),
            text: c.name,
            ok: L10n.tr("Rename", "改名", "改名"),
            cancel: L10n.tr("Cancel", "取消", "取消"))
        guard let typed else { return }
        let name = String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(L10n.isEnglish ? 12 : 8))
        guard !name.isEmpty, name != c.name else { return }
        c.name = name
        c.pet()
        persist()
    }

    // MARK: - 面板

    private var panelCritter: Critter? { room.critters.first { $0.id == critterKeeper.panelID } }

    private func critterPanelInfo() -> SnakePanelInfo? {
        guard let c = panelCritter else { return nil }
        let days = max(0, Int(Date().timeIntervalSince(c.adoptedAt) / 86400))
        let since: String = days == 0 ? L10n.tr("Moved in today", "今天搬来的", "今天搬來的")
            : L10n.tr("Home for \(days)d", "来家里 \(days) 天", "來家裡 \(days) 天")
        return SnakePanelInfo(name: c.name,
                              summary: "\(c.kind.displayName) · \(c.moodText)",
                              line: "\(since) · " + L10n.tr("Treats: \(c.treatsFed)", "零食 \(c.treatsFed) 次", "零食 \(c.treatsFed) 次"),
                              countLine: L10n.tr("At home: \(ownedCritters(c.kind).count)/\(CritterRules.maxEach)",
                                                 "家里有 \(ownedCritters(c.kind).count)/\(CritterRules.maxEach) 只",
                                                 "家裡有 \(ownedCritters(c.kind).count)/\(CritterRules.maxEach) 隻"),
                              portrait: c.book.portrait(),
                              mood: c.mood, fullness: c.fullness, bond: c.bond,
                              errands: errands(for: c))
    }
}
