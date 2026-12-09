#if canImport(AppKit) && !WINSHIM
import AppKit
import UserNotifications

/// Mac 的"好久没见"通知：交给系统的通知中心，CatNest 关掉了也能准时弹出来
@MainActor
final class MissYouNotifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = MissYouNotifier()
    private let id = "catnest.miss-you"
    private var ready = false
    /// 点了通知（AppDelegate 让宠物跑出来）
    var onOpened: (@MainActor () -> Void)?

    /// 只有从 CatNest.app 打开才能用系统通知（直接跑调试程序时系统会直接报错退出）
    static var available: Bool { Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil }

    func setup() {
        guard Self.available, !ready else { return }
        ready = true
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        // 第一次会问你"允许 CatNest 发通知吗"
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            Log.debug(granted ? "通知：已允许" : "通知：没有允许")
        }
    }

    /// 约好 after 秒以后弹（之前约的会被换掉）
    func schedule(after: TimeInterval, title: String, body: String) {
        guard ready else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, after), repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.add(request) { error in
            if let error { Log.debug("通知没约上：\(error.localizedDescription)") }
        }
    }

    /// 马上弹一条
    func showNow(title: String, body: String) { schedule(after: 1, title: title, body: body) }

    // CatNest 开着的时候也要显示出来（默认是不显示的）
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    // 点了通知：让宠物出来
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        Task { @MainActor in MissYouNotifier.shared.onOpened?() }
        completionHandler()
    }
}

extension AppDelegate {
    func setupMissYou() {
        MissYouNotifier.shared.onOpened = { [unowned self] in
            if self.save.userHidden { self.setUserHidden(false) }
            self.statusBar.refresh()
        }
        MissYouNotifier.shared.setup()
        refreshMissYou(force: true)
    }

    func scheduleMissYouNotice(after: TimeInterval, title: String, body: String) {
        MissYouNotifier.shared.schedule(after: after, title: title, body: body)
    }

    /// Mac 已经提前约好了，不用再弹
    func showMissYouNow(title: String, body: String) {}
}
#endif
