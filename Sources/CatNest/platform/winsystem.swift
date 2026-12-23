#if !canImport(AppKit) || WINSHIM
import Foundation
#if canImport(QuartzCore)
import QuartzCore
#endif
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// =============================================================================
// WinKit 第三部分：Windows 版的"系统那一层"。
// 跟 Mac 上 WindowScanner.swift、StatusBarController.swift、CatNestApp.swift、AppDelegateMac.swift
// 一一对应，接口一样，共用代码不用知道自己跑在哪个系统上。
// =============================================================================

// MARK: - 别的程序的窗口（猫要跳上去）

@MainActor
enum WindowScanner {
    static let myPID = ProcessInfo.processInfo.processIdentifier
    static let dockLevel = 20               // 比这个高的"窗口"不算遮挡（Windows 上我们只用 0 和 3）

    /// 屏幕上能看到的窗口，从最前到最后（不包括我们自己的）
    static func visibleWindows() -> [WindowInfo] {
        Desk.hidingRoomWindows(Backend.windows().filter { $0.ownerPID != myPID })
    }

    static func window(id: CGWindowID) -> WindowInfo? { Backend.window(id) }

    /// 点 p 有没有被 list 里排在 index 之前（更靠前）的窗口挡住
    static func isCovered(_ p: CGPoint, before index: Int, in list: [WindowInfo]) -> Bool {
        list.prefix(index).contains {
            $0.layer >= 0 && $0.layer < dockLevel && $0.alpha > 0.05 && $0.frame.contains(p)
        }
    }

    /// 猫趴着的那块窗口边有没有被别的窗口盖住
    static func isPerchCovered(windowID: CGWindowID, at p: CGPoint) -> Bool {
        let list = visibleWindows()
        guard let i = list.firstIndex(where: { $0.id == windowID }) else { return true }
        return isCovered(p, before: i, in: list)
    }

    /// 哪些屏幕正被"最前面的程序"全屏占着（看视频、玩游戏）
    static func fullscreenScreens() -> [NSScreen] {
        guard let front = Backend.foregroundWindow(), front.ownerPID != myPID else { return [] }
        let w = front.frame
        return NSScreen.screens.filter { s in
            let f = s.frame
            return abs(w.minX - f.minX) <= 1 && abs(w.maxX - f.maxX) <= 1
                && abs(w.minY - f.minY) <= 1 && abs(w.maxY - f.maxY) <= 1
        }
    }
}

// MARK: - 托盘图标（Windows 上没有菜单栏，猫爪放在右下角的通知区域）

@MainActor
final class StatusBarController {
    static weak var current: StatusBarController?

    /// 整个菜单（见 AppMenu.swift，和 Mac 版用的是同一份）
    var treeProvider: (@MainActor () -> [MenuAction])?

    init() {
        let icon = Self.pawIcon()
        Backend.setTrayIcon(pixels: icon.pixels, width: icon.size, height: icon.size, tooltip: "CatNest")
        Self.current = self
    }

    /// 鼠标停在托盘图标上时显示的字：菜单里加粗的那一行（名字）
    func refresh() {
        guard let title = treeProvider?().first(where: \.bold)?.title else { return }
        Backend.setTrayTooltip("CatNest · \(title)")
    }

    /// 托盘图标在屏幕上的位置（教程的气泡要指着它）
    var iconFrame: CGRect? { Backend.trayIconFrame() }

    /// 点了托盘图标：弹出菜单，等你选一项
    func showMenu() {
        if let tree = treeProvider?() { popUp(tree) }
    }

    /// 在鼠标旁边弹出一个菜单（托盘图标、右键物件）
    func popUp(_ tree: [MenuAction]) {
        var runs: [@MainActor () -> Void] = []
        let items = Self.entries(tree, runs: &runs)
        guard let chosen = Backend.popupMenu(items, at: NSEvent.mouseLocation), runs.indices.contains(chosen - 1) else { return }
        runs[chosen - 1]()
    }

    /// MenuAction → 系统菜单项。能点的按顺序编号 1、2、3……，点了以后按编号找回要做的事
    static func entries(_ actions: [MenuAction], runs: inout [@MainActor () -> Void]) -> [WinMenuEntry] {
        actions.map { a in
            if a.isSeparator { return .separator }
            if !a.children.isEmpty {
                return WinMenuEntry(id: -1, title: a.title, bold: a.bold, children: entries(a.children, runs: &runs))
            }
            guard a.enabled else { return WinMenuEntry(id: -1, title: a.title, enabled: false, checked: a.checked, bold: a.bold) }
            runs.append(a.run)
            return WinMenuEntry(id: runs.count, title: a.title, checked: a.checked, bold: a.bold)
        }
    }

    /// 托盘里的小猫爪（32×32，橙色肉垫 + 深色描边）
    private static func pawIcon() -> (pixels: [UInt32], size: Int) {
        let rows = [
            "................",
            "...##......##...",
            "..#oo#....#oo#..",
            "..#oo#....#oo#..",
            "...##..##..##...",
            "......#oo#......",
            ".##...#oo#...##.",
            "#oo#...##...#oo#",
            "#oo#........#oo#",
            ".##...####...##.",
            ".....#oooo#.....",
            "....#oooooo#....",
            "....#oooooo#....",
            "....#oooooo#....",
            ".....######.....",
            "................",
        ]
        let size = 32, k = 2
        var px = [UInt32](repeating: 0, count: size * size)
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() {
                let c: UInt32
                switch ch {
                case "#": c = 0xFF5A3A22            // 深棕描边
                case "o": c = 0xFFF0A04B            // 橙色肉垫
                default: continue
                }
                for dy in 0..<k { for dx in 0..<k { px[(y * k + dy) * size + x * k + dx] = c } }
            }
        }
        return (px, size)
    }
}

// MARK: - 程序入口

@MainActor
enum WinApp {
    static weak var delegate: AppDelegate?

    /// 系统发来的事：睡眠、唤醒、显示器变化、点了托盘……
    static func handle(_ e: WinSystemEvent) {
        switch e {
        case .trayClick:
            StatusBarController.current?.showMenu()
            return
        case .displaysChanged:
            NSScreen.invalidate()
        default:
            break
        }
        guard let d = delegate else { return }
        switch e {
        case .willSleep: d.systemWillSleep()
        case .didWake: d.systemDidWake()
        case .displayOff: d.displaysDidSleep()
        case .displayOn: d.displaysDidWake()
        case .displaysChanged: d.screensChanged()
        case .foregroundChanged: d.spaceOrAppChanged()
        case .endSession: d.persist()
        case .trayClick: break
        }
    }
}

/// Windows 版的程序入口，和 Mac 版同名，都由 Sources/catnestmain/main.swift 调用
@MainActor
public enum CatNestApp {
    public static func main() {
        guard let options = LaunchOptions.parse(CommandLine.arguments) else { exit(1) }
        // 已经开着一只了（双击了两次）：不再开第二个
        guard Backend.start() else { exit(0) }

        Backend.onMouse = { h, kind, p, delta in
            MainActor.assumeIsolated { WinKit.dispatchMouse(h, kind, p, delta: delta) }
        }
        Backend.onIdle = {
            MainActor.assumeIsolated { WinKit.flush() }
        }
        Backend.onSystem = { e in
            MainActor.assumeIsolated { WinApp.handle(e) }
        }

        let delegate = AppDelegate(options: options)
        NSApplication.shared.delegate = delegate
        WinApp.delegate = delegate
        delegate.applicationDidFinishLaunching(Notification(name: Notification.Name("CatNestDidLaunch")))
        withExtendedLifetime(delegate) {
            Backend.runMainLoop()
        }
        delegate.applicationWillTerminate(Notification(name: Notification.Name("CatNestWillTerminate")))
    }
}

// MARK: - AppDelegate 里只有 Windows 才有的部分（Mac 版在 AppDelegateMac.swift）

extension AppDelegate {
    /// 系统事件由 WinApp.handle 转过来，这里不用做什么
    func observeSystemEvents() {}

    func askText(title: String, message: String, text: String, ok: String, cancel: String) -> String? {
        Backend.askText(title: title, message: message, text: text, ok: ok, cancel: cancel)
    }

    /// Windows 的确定 / 取消按钮文字由系统决定，ok、cancel 用不上
    func confirm(title: String, message: String, ok: String, cancel: String, safeDefault: Bool = false) -> Bool {
        Backend.messageBox(title: title, text: message, okCancel: true, warning: false, cancelIsDefault: safeDefault)
    }

    func notify(title: String, message: String, warning: Bool = false) {
        _ = Backend.messageBox(title: title, text: message, okCancel: false, warning: warning)
    }

    // "好久没见"（见 MissYou.swift）：Windows 不能提前约系统通知，只在 CatNest 开着时从托盘冒气泡
    func setupMissYou() {}
    func scheduleMissYouNotice(after: TimeInterval, title: String, body: String) {}
    func showMissYouNow(title: String, body: String) {
        Backend.trayBalloon(title: title, text: body)
    }
}
#endif
