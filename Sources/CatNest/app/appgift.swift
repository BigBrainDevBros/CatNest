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

extension AppDelegate {
    /// 每 1.5 秒看一次：该发就发。新手教程开着、正在学习、有全屏 App 时先等等，别突然弹出来
    func giftTick() {
        guard HolidayGift.due(received: save.holidayGift, awaitingStarter: awaitingStarter, now: Date()),
              !tutorial.isVisible, !isStudying, !save.userHidden,
              Desk.fullscreenFrames.isEmpty else { return }
        save.holidayGift = HolidayGift.id           // 先记下来、存好，再弹窗：中途退出也不会发两次
        addFish(HolidayGift.fish)
        cats.forEach { $0.celebrate() }
        persist()
        after(0.1) { [weak self] in
            self?.notify(title: HolidayGift.title, message: HolidayGift.message)
        }
    }
}
