import Foundation

/// 节日礼物：一次性的小惊喜。每个存档只发一次
enum HolidayGift {
    static let id = "xmas2026"
    static let fish = 1000
    /// 2027-02-01 00:00 UTC 以后就不发了
    static let endsAt = Date(timeIntervalSince1970: 1_801_440_000)

    static func due(received: String?, awaitingStarter: Bool, now: Date) -> Bool {
        received != id && !awaitingStarter && now < endsAt
    }

    static var title: String { "Merry Christmas" }
    static var message: String {
        L10n.tr("Even's account got banned, so Even grabbed Luffy's computer to send you a Christmas Gift.\n\nMerry Christmas\n\n+\(fish) fish treats",
                "even号被封了抢了路费电脑给你们送 Christmas Gift\n\nMerry Christmas\n\n+\(fish) 小鱼干",
                "even號被封了搶了路費電腦給你們送 Christmas Gift\n\nMerry Christmas\n\n+\(fish) 小魚乾")
    }
}

/// 圣诞限定服装：2027-01-07 00:00 UTC 之前打开 App，每个存档免费领一套，领到就一直是你的
enum SantaGift {
    static let endsAt = Date(timeIntervalSince1970: 1_799_280_000)

    static func due(owned: [String]?, awaitingStarter: Bool, now: Date) -> Bool {
        !(owned ?? []).contains(Accessory.santaSuit.rawValue) && !awaitingStarter && now < endsAt
    }

    static var title: String { L10n.tr("Limited Santa Suit", "圣诞限定服装", "聖誕限定服裝") }
    static var message: String {
        L10n.tr("You got a free Santa suit, and it's yours to keep. Your cats are already wearing it.\n\nTake it off or put it on: paw menu > Display > Santa Suit.",
                "送你一套圣诞服，领到就一直是你的。猫咪们已经穿上啦！\n\n想脱下或再穿：猫爪 → 显示 → 圣诞服。",
                "送你一套聖誕服，領到就一直是你的。貓咪們已經穿上啦！\n\n想脫下或再穿：貓爪 → 顯示 → 聖誕服。")
    }
    static var messageNoCat: String {
        L10n.tr("You got a free Santa suit, and it's yours to keep. It fits cats: when you have one, put it on from the paw menu > Display.",
                "送你一套圣诞服，领到就一直是你的。它是给猫穿的：等你有了猫，在猫爪 → 显示 里给它穿上。",
                "送你一套聖誕服，領到就一直是你的。它是給貓穿的：等你有了貓，在貓爪 → 顯示 裡給它穿上。")
    }
}

extension AppDelegate {
    /// 每 1.5 秒看一次：该发就发。新手教程开着、正在学习、有全屏 App 时先等等，别突然弹出来
    func giftTick() {
        let now = Date()
        let fish = HolidayGift.due(received: save.holidayGift, awaitingStarter: awaitingStarter, now: now)
        let suit = SantaGift.due(owned: save.unlockedAccessories, awaitingStarter: awaitingStarter, now: now)
        guard fish || suit, !tutorial.isVisible, !isStudying, !save.userHidden,
              Desk.fullscreenFrames.isEmpty else { return }
        // 先记下来、存好，再弹窗：中途退出也不会发两次
        if fish {
            save.holidayGift = HolidayGift.id
            addFish(HolidayGift.fish)
        }
        if suit {
            save.unlockedAccessories = (save.unlockedAccessories ?? []) + [Accessory.santaSuit.rawValue]
            wearSantaSuit(true)
        }
        cats.forEach { $0.celebrate() }
        persist()
        let suitText = records.isEmpty ? SantaGift.messageNoCat : SantaGift.message
        let text = [fish ? HolidayGift.message : nil, suit ? suitText : nil].compactMap { $0 }.joined(separator: "\n\n")
        after(0.1) { [weak self] in
            self?.notify(title: fish ? HolidayGift.title : SantaGift.title, message: text)
        }
    }

    // MARK: - 圣诞服

    var ownsSantaSuit: Bool { (save.unlockedAccessories ?? []).contains(Accessory.santaSuit.rawValue) }
    var allWearSantaSuit: Bool { !records.isEmpty && records.allSatisfy { $0.equippedAccessory == .santaSuit } }

    /// 猫爪 → 显示 → 圣诞服：全家一起穿 / 一起脱
    func toggleSantaSuit() {
        wearSantaSuit(!allWearSantaSuit)
        infoPanel.refreshIfVisible()
        persist()
    }

    /// 穿上时记住原来戴的饰品，脱下来再戴回去
    private func wearSantaSuit(_ on: Bool) {
        for r in records {
            guard on != (r.equippedAccessory == .santaSuit), let cat = cats.first(where: { $0.id == r.id }) else { continue }
            let next: Accessory? = on ? .santaSuit : r.accessoryBefore
            cat.equippedAccessory = next
            updateRecord(of: cat) {
                $0.accessoryBefore = on ? $0.equippedAccessory : nil
                $0.equippedAccessory = next
            }
        }
    }
}
