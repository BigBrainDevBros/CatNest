import Foundation

/// "好久没见"：宠物 24 小时没出现在桌面上（你把它们藏起来了，或者把 CatNest 关掉了），
/// 屏幕右上角弹一条通知，说它想你了。
///
/// - Mac：提前跟系统约好"24 小时后弹"。CatNest 关掉了也会准时弹；你一回来就往后推。
///   点通知会打开 CatNest，宠物自己跑出来。
/// - Windows：CatNest 开着、宠物藏起来满 24 小时，从托盘冒一个气泡。
enum MissYou {
    static let delay: TimeInterval = 24 * 3600
    /// 宠物在桌面上时，每隔多久把约好的通知往后推一次
    static let refreshEvery: TimeInterval = 30 * 60

    /// 通知的标题和正文（random 让每次说的话不一样）
    static func message(name: String, variant: Int) -> (title: String, body: String) {
        switch variant % 4 {
        case 0:
            return (L10n.tr("\(name) misses you", "\(name)好久没见到你了", "\(name)好久沒見到你了"),
                    L10n.tr("It has been waiting in its little nest. Come say hi when you have a moment.",
                            "它一直在小窝里等你，有空回来看看它吧～",
                            "牠一直在小窩裡等你，有空回來看看牠吧～"))
        case 1:
            return (L10n.tr("\(name) is thinking of you", "\(name)有点想你", "\(name)有點想你"),
                    L10n.tr("It has been a whole day. Come back for a pat?",
                            "已经一整天没见到你啦，回来摸摸它吧",
                            "已經一整天沒見到你啦，回來摸摸牠吧"))
        case 2:
            return (L10n.tr("\(name) is waiting by the window", "\(name)趴在窗边等你", "\(name)趴在窗邊等你"),
                    L10n.tr("It keeps looking at the door. Maybe it wants to play with you.",
                            "它一直往门口看，好像想和你一起玩",
                            "牠一直往門口看，好像想和你一起玩"))
        default:
            return (L10n.tr("\(name) saved you a spot", "\(name)给你留了个位置", "\(name)給你留了個位置"),
                    L10n.tr("The cozy spot next to it is still warm. Drop by soon!",
                            "它旁边暖暖的位置还给你留着，快回来吧！",
                            "牠旁邊暖暖的位置還給你留著，快回來吧！"))
        }
    }
}

/// Windows 那边用到的状态（Mac 由系统记着时间）
struct MissYouState {
    var lastScheduled: Date?        // 上次跟系统约通知的时间（Mac）
    var hiddenAt: Date?             // 宠物从什么时候开始藏起来（Windows）
    var shown = false               // 这次已经提醒过了（Windows）
}

extension AppDelegate {
    /// 通知里提到的宠物：先找猫，再找狗、蛇、鱼缸里的
    var missYouName: String? {
        if let c = records.first { return c.name }
        if let d = dogRecords.first { return d.name }
        if let s = save.snakes?.first { return s.name }
        return save.aquarium?.creatures.first?.name
    }

    /// 重新约一次"24 小时后提醒"（宠物在桌面上、刚藏起来、CatNest 要关了，都调这个）
    func refreshMissYou(force: Bool = false) {
        let now = Date()
        if !force, let last = missYou.lastScheduled, now.timeIntervalSince(last) < MissYou.refreshEvery { return }
        guard let name = missYouName, !awaitingStarter else { return }
        missYou.lastScheduled = now
        let m = MissYou.message(name: name, variant: Int.random(in: 0..<4))
        scheduleMissYouNotice(after: options.debugMissYou ? 15 : MissYou.delay, title: m.title, body: m.body)
    }

    /// 每 1.5 秒看一下
    func missYouTick() {
        if !save.userHidden {
            missYou.hiddenAt = nil
            missYou.shown = false
            refreshMissYou()
            return
        }
        // 藏起来了：Mac 的通知已经约好了；Windows 自己数时间
        let now = Date()
        if missYou.hiddenAt == nil { missYou.hiddenAt = now }
        guard !missYou.shown, let since = missYou.hiddenAt, now.timeIntervalSince(since) >= MissYou.delay,
              let name = missYouName else { return }
        missYou.shown = true
        let m = MissYou.message(name: name, variant: Int.random(in: 0..<4))
        showMissYouNow(title: m.title, body: m.body)
    }
}
