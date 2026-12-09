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

    var infoProvider: (@MainActor () -> MenuInfo)?
    var onFeed: (@MainActor () -> Void)?
    var onRefillTreats: (@MainActor () -> Void)?
    var onShop: (@MainActor () -> Void)?
    var onWalkDog: (@MainActor () -> Void)?
    var onTutorial: (@MainActor () -> Void)?
    var onToggleHidden: (@MainActor () -> Void)?
    var onRedeemPromo: (@MainActor () -> Void)?
    var onToggleFullscreen: (@MainActor () -> Void)?
    var onToggleCalm: (@MainActor () -> Void)?
    var onToggleGhost: (@MainActor () -> Void)?
    var onToggleFocus: (@MainActor () -> Void)?
    var onSettings: (@MainActor () -> Void)?
    var onCollection: (@MainActor () -> Void)?
    var onUpdate: (@MainActor () -> Void)?             // 一键更新目前只有 Mac 版         // 图鉴面板目前只有 Mac 版           // 设置面板目前只有 Mac 版，托盘里先不放
    var onChangeLanguage: (@MainActor (AppLanguage) -> Void)?

    private enum Item: Int {
        case feed = 1, treats, shop, tutorial, toggle, quit, walk, redeem, fullscreen, calm, ghost, focus
        case language = 100           // 100 + 第几种语言
        case play = 200               // 200 + "一起玩"里的第几项
        case top = 300                // 300 + 开关里的第几项（全屏小屋、选第一只宠物）
    }

    init() {
        let icon = Self.pawIcon()
        Backend.setTrayIcon(pixels: icon.pixels, width: icon.size, height: icon.size, tooltip: "CatNest")
        Self.current = self
    }

    func refresh() {
        guard let info = infoProvider?() else { return }
        Backend.setTrayTooltip("CatNest · \(info.title)")
    }

    /// 托盘图标在屏幕上的位置（教程的气泡要指着它）
    var iconFrame: CGRect? { Backend.trayIconFrame() }

    /// 点了托盘图标：弹出菜单，等你选一项
    func showMenu() {
        guard let info = infoProvider?() else { return }
        var items: [WinMenuEntry] = [WinMenuEntry(id: -1, title: info.title, enabled: false, bold: true)]
        // 没有猫的时候有几行是空的：空的就不放
        for line in [info.coatLine, info.companionLine, info.growthLine, info.fedLine] where !line.isEmpty {
            items.append(WinMenuEntry(id: -1, title: line, enabled: false))
        }
        items.append(WinMenuEntry(id: -1, title: L10n.tr("Fish treats: \(info.fish)", "小鱼干：\(info.fish)", "小魚乾：\(info.fish)")
                + (info.nextToyPrice.map { L10n.tr(" (next toy: \($0))", "（下一个玩具要 \($0)）", "（下一個玩具要 \($0)）") } ?? ""),
                                  enabled: false))
        items.append(.separator)
        items.append(WinMenuEntry(id: Item.feed.rawValue, title: L10n.tr("Refill Food & Water", "加满猫粮和水", "加滿貓糧和水")))
        if info.isHousehold {
            // 没有猫：不放猫条
        } else if info.treatsMissing > 0 {
            let n = info.treatsMissing, c = info.treatsCost
            items.append(WinMenuEntry(id: Item.treats.rawValue,
                                      title: L10n.tr("Restock \(n) cat treat\(n == 1 ? "" : "s") (\(c) fish)",
                                                     "用小鱼干补满猫条（\(n) 根，\(c) 条）",
                                                     "用小魚乾補滿貓條（\(n) 根，\(c) 條）"),
                                      enabled: info.fish >= c))
        } else {
            items.append(WinMenuEntry(id: Item.treats.rawValue, title: L10n.tr("Cat treat shelf is full", "猫条架是满的", "貓條架是滿的"),
                                      enabled: false))
        }
        items.append(WinMenuEntry(id: Item.shop.rawValue, title: L10n.tr("Fish Shop…", "小鱼干商店…", "小魚乾商店…")))
        items.append(WinMenuEntry(id: Item.redeem.rawValue, title: L10n.tr("Redeem Code…", "兑换码…", "兌換碼…")))
        if let walk = info.walkDogTitle { items.append(WinMenuEntry(id: Item.walk.rawValue, title: walk)) }
        let lines = info.diaryLines.isEmpty ? [L10n.tr("Nothing yet", "还没有什么事", "還沒有什麼事")] : info.diaryLines
        let diaryTitle = info.isHousehold ? L10n.tr("Pet Diary", "宠物日记", "寵物日記") : L10n.tr("Cat Diary", "猫日记", "貓日記")
        items.append(WinMenuEntry(id: -1, title: diaryTitle,
                                  children: lines.map { WinMenuEntry(id: -1, title: $0, enabled: false) }))
        items.append(.separator)
        let toggleTitle: String
        if info.isHousehold {
            toggleTitle = info.isHidden ? L10n.tr("Show Pets", "显示宠物", "顯示寵物") : L10n.tr("Hide Pets", "隐藏宠物", "隱藏寵物")
        } else {
            toggleTitle = info.isHidden ? L10n.tr("Show Cat", "显示猫咪", "顯示貓咪") : L10n.tr("Hide Cat", "隐藏猫咪", "隱藏貓咪")
        }
        items.append(WinMenuEntry(id: Item.toggle.rawValue, title: toggleTitle))
        items.append(WinMenuEntry(id: Item.fullscreen.rawValue, title: L10n.tr("Hide in Fullscreen", "全屏时隐藏", "全螢幕時隱藏"),
                                  checked: info.hideInFullscreen))
        items.append(WinMenuEntry(id: Item.calm.rawValue,
                                  title: info.workflowLabel.map { L10n.tr("Calm Mode (\($0))", "安静模式（\($0)）", "安靜模式（\($0)）") }
                                      ?? L10n.tr("Calm Mode", "安静模式", "安靜模式"),
                                  checked: info.calmMode))
        items.append(WinMenuEntry(id: Item.ghost.rawValue,
                                  title: L10n.tr("Ghost Mode (Click-Through)", "穿透模式（不挡点击）", "穿透模式（不擋點擊）"),
                                  checked: info.ghostMode))
        items.append(WinMenuEntry(id: Item.focus.rawValue,
                                  title: info.focusRemainingLabel.map { L10n.tr("Stop Focus (\($0) left)", "停止专注（剩余 \($0)）", "停止專注（剩餘 \($0)）") }
                                      ?? L10n.tr("Start 25m Focus Session", "开始 25 分钟专注", "開始 25 分鐘專注"),
                                  checked: info.focusRemainingLabel != nil))
        // 开关（全屏小屋……）和"一起玩"子菜单：内容由 AppDelegate 给
        for (i, a) in info.topActions.enumerated() {
            items.append(WinMenuEntry(id: Item.top.rawValue + i, title: a.title, enabled: a.enabled, checked: a.checked))
        }
        if !info.playActions.isEmpty {
            items.append(WinMenuEntry(id: -1, title: L10n.tr("Play Together", "一起玩", "一起玩"),
                                      children: info.playActions.enumerated().map { i, a in
                                          WinMenuEntry(id: Item.play.rawValue + i, title: a.title, enabled: a.enabled, checked: a.checked)
                                      }))
        }
        items.append(WinMenuEntry(id: Item.tutorial.rawValue, title: L10n.tr("Show Tutorial", "新手教程", "新手教學")))
        items.append(WinMenuEntry(id: -1, title: L10n.tr("Language", "语言", "語言"),
                                  children: AppLanguage.allCases.enumerated().map { i, lang in
                                      WinMenuEntry(id: Item.language.rawValue + i, title: lang.menuTitle, checked: L10n.override == lang)
                                  }))
        items.append(.separator)
        items.append(WinMenuEntry(id: Item.quit.rawValue, title: L10n.tr("Quit CatNest", "退出 CatNest", "退出 CatNest")))

        guard let chosen = Backend.popupMenu(items, at: NSEvent.mouseLocation) else { return }
        if chosen >= Item.top.rawValue {
            let i = chosen - Item.top.rawValue
            if info.topActions.indices.contains(i) { info.topActions[i].run() }
            return
        }
        if chosen >= Item.play.rawValue {
            let i = chosen - Item.play.rawValue
            if info.playActions.indices.contains(i) { info.playActions[i].run() }
            return
        }
        if chosen >= Item.language.rawValue {
            let all = AppLanguage.allCases
            let i = chosen - Item.language.rawValue
            if i >= 0 && i < all.count { onChangeLanguage?(all[i]) }
            return
        }
        switch Item(rawValue: chosen) {
        case .feed: onFeed?()
        case .treats: onRefillTreats?()
        case .shop: onShop?()
        case .walk: onWalkDog?()
        case .redeem: onRedeemPromo?()
        case .fullscreen: onToggleFullscreen?()
        case .calm: onToggleCalm?()
        case .ghost: onToggleGhost?()
        case .focus: onToggleFocus?()
        case .tutorial: onTutorial?()
        case .toggle: onToggleHidden?()
        case .quit: NSApp.terminate(nil)
        default: break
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
}
#endif
