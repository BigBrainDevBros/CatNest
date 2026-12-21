#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// AppDelegate 里和小老虎有关的东西（扩展里不能加新的存储属性）
@MainActor
final class TigerKeeper {
    var panel: SnakePanelController?        // 和蛇共用一样的小卡片：喂零食、摸摸、改名
    var panelTigerID: UUID?
    var registered = false
}

/// 养小老虎：放到桌面上、喂零食、改名、存档。老虎本身在 Tiger.swift，样子在 TigerArt.swift
extension AppDelegate {

    func setupTigers() {
        if !tigerKeeper.registered {
            tigerKeeper.registered = true
            // 猫会远远地看老虎
            room.attractionSources.append { [weak room] in
                room?.tigers.flatMap { $0.attractions } ?? []
            }
            // 开局选了老虎：马上放到桌面上，教程也指着它
            starterChosenHooks.append { [unowned self] pet in
                if pet == .tiger { self.syncTigerRecords() }
            }
            starterFrames[.tiger] = { [unowned self] in self.room.tigers.first?.spriteFrame }
        }
        let panel = SnakePanelController()
        panel.infoProvider = { [unowned self] in self.tigerPanelInfo() }
        panel.onFeed = { [unowned self] in
            if let tiger = self.panelTiger { self.feedTiger(tiger) }
        }
        panel.onPet = { [unowned self] in self.panelTiger?.pet() }
        panel.onRename = { [unowned self] in
            if let tiger = self.panelTiger { self.renameTiger(tiger) }
        }
        tigerKeeper.panel = panel
        room.tigers = (save.tigers ?? []).prefix(TigerRules.maxTigers).map(makeTiger)
    }

    func makeTiger(_ r: TigerRecord) -> Tiger {
        let tiger = Tiger(record: r, room: room)
        tiger.onClick = { tiger in tiger.pet() }
        tiger.onRightClick = { [unowned self] tiger in
            self.infoPanel.close()
            self.shop.close()
            self.dogPanel.close()
            self.snakeKeeper.panel?.close()
            self.tigerKeeper.panelTigerID = tiger.id
            self.tigerKeeper.panel?.show(near: tiger.spriteFrame)
        }
        return tiger
    }

    /// 存档前：把桌面上的老虎写回 save.tigers（存档里有、桌面上还没有的先放出来）
    func syncTigerRecords() {
        guard let room else { return }
        for r in save.tigers ?? [] where !room.tigers.contains(where: { $0.id == r.id }) {
            guard room.tigers.count < TigerRules.maxTigers else { break }
            room.tigers.append(makeTiger(r))
        }
        let list = room.tigers.map(\.record)
        if !(list.isEmpty && save.tigers == nil) { save.tigers = list }
    }

    // MARK: - 照顾

    func feedTiger(_ tiger: Tiger) {
        guard tiger.feedTreat() else { return }         // 吃饱了：不要
        addFish(1)
        awardDailyCareBonusIfNeeded()
        completeWish(.pamperPet)
        writeDiary(L10n.tr("Gave \(tiger.name) a treat. It purred like a little engine.",
                           "喂了\(tiger.name)一块零食，它呼噜呼噜得像个小马达",
                           "餵了\(tiger.name)一塊零食，牠呼嚕呼嚕得像個小馬達"),
                   key: "tiger-treat-\(tiger.id)", every: 1800)
        persist()
    }

    func renameTiger(_ tiger: Tiger) {
        let typed = askText(
            title: L10n.tr("Rename \(tiger.name)", "给 \(tiger.name) 改名", "給 \(tiger.name) 改名"),
            message: L10n.tr("Up to 12 characters.", "最多 8 个字。", "最多 8 個字。"),
            text: tiger.name,
            ok: L10n.tr("Rename", "改名", "改名"),
            cancel: L10n.tr("Cancel", "取消", "取消"))
        guard let typed else { return }
        let name = String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(L10n.isEnglish ? 12 : 8))
        guard !name.isEmpty, name != tiger.name else { return }
        tiger.name = name
        tiger.pet()
        persist()
    }

    // MARK: - 面板

    var panelTiger: Tiger? { room.tigers.first { $0.id == tigerKeeper.panelTigerID } }

    private func tigerPanelInfo() -> SnakePanelInfo? {
        guard let tiger = panelTiger else { return nil }
        let days = max(0, Int(Date().timeIntervalSince(tiger.adoptedAt) / 86400))
        let since: String = days == 0 ? L10n.tr("Moved in today", "今天搬来的", "今天搬來的")
            : L10n.tr("Home for \(days)d", "来家里 \(days) 天", "來家裡 \(days) 天")
        let line = "\(since) · " + L10n.tr("Treats: \(tiger.treatsFed)", "零食 \(tiger.treatsFed) 次", "零食 \(tiger.treatsFed) 次")
        return SnakePanelInfo(name: tiger.name,
                              summary: "\(StarterPet.tiger.displayName) · \(tiger.moodText)",
                              line: line,
                              countLine: L10n.tr("Scroll on it to scratch its chin", "在它身上滚动滚轮：挠下巴", "在牠身上捲動滾輪：撓下巴"),
                              portrait: tiger.book.portrait(),
                              mood: tiger.mood, fullness: tiger.fullness, bond: tiger.bond)
    }
}
