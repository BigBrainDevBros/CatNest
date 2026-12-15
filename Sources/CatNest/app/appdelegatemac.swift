#if canImport(AppKit) && !WINSHIM
import AppKit

/// AppDelegate 里只有 Mac 才有的部分：听系统通知、弹改名输入框。
/// （Windows 版的同名函数在 WinApp.swift 里。）
extension AppDelegate {

    /// 听系统事件：睡眠 / 唤醒、屏幕黑了 / 亮了、切换桌面、换前台 App、显示器变化
    func observeSystemEvents() {
        // 注意：睡眠、切换桌面这些通知在 NSWorkspace 自己的通知中心里，不在 NotificationCenter.default
        let ws = NSWorkspace.shared.notificationCenter
        func on(_ center: NotificationCenter, _ name: Notification.Name, _ body: @escaping @MainActor (AppDelegate) -> Void) {
            _ = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    if let self { body(self) }
                }
            }
        }
        on(ws, NSWorkspace.willSleepNotification) { $0.systemWillSleep() }
        on(ws, NSWorkspace.didWakeNotification) { $0.systemDidWake() }
        on(ws, NSWorkspace.screensDidSleepNotification) { $0.displaysDidSleep() }
        on(ws, NSWorkspace.screensDidWakeNotification) { $0.displaysDidWake() }
        on(ws, NSWorkspace.activeSpaceDidChangeNotification) { $0.spaceOrAppChanged() }
        on(ws, NSWorkspace.didActivateApplicationNotification) { $0.spaceOrAppChanged() }
        on(.default, NSApplication.didChangeScreenParametersNotification) { $0.screensChanged() }
    }

    /// 弹一个带输入框的对话框。点"确定"返回输入的文字，点"取消"返回 nil
    func askText(title: String, message: String, text: String, ok: String, cancel: String) -> String? {
        NSApp.activate(ignoringOtherApps: true)         // 要打字，得先把我们的 App 切到前台
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
        field.stringValue = text
        alert.accessoryView = field
        alert.addButton(withTitle: ok)
        alert.addButton(withTitle: cancel)
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        return field.stringValue
    }

    /// 弹一个"确定 / 取消"对话框，点了确定返回 true
    /// safeDefault：按回车 = "取消"（送走宠物这种不好撤销的事，免得打字时一个回车就确认了）
    func confirm(title: String, message: String, ok: String, cancel: String, safeDefault: Bool = false) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: ok)
        alert.addButton(withTitle: cancel)
        if safeDefault {
            alert.buttons[0].keyEquivalent = ""
            alert.buttons[1].keyEquivalent = "\r"
        }
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// 弹一个只有"好"按钮的提示
    func notify(title: String, message: String, warning: Bool = false) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        if warning { alert.alertStyle = .warning }
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }
}
#endif
