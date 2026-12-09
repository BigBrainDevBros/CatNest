#if canImport(AppKit) && !WINSHIM
import AppKit


/// 用 CoreGraphics 的窗口列表 API 查询屏幕上有哪些窗口。
/// 只读位置和大小不需要"屏幕录制"权限（读窗口标题才需要，我们不读）。
@MainActor
enum WindowScanner {
    nonisolated static let myPID = ProcessInfo.processInfo.processIdentifier
    static let dockLevel = Int(CGWindowLevelForKey(.dockWindow))
    private static let scanQueue = DispatchQueue(label: "com.catnest.windowscanner", qos: .utility)
    private static var cachedList: [WindowInfo] = []
    private static var cachedAt: CFTimeInterval = -100
    private static var isRefreshing = false

    private static var cacheTTL: CFTimeInterval {
        ProcessInfo.processInfo.isLowPowerModeEnabled ? 0.6 : 0.25
    }

    /// 当前屏幕上能看到的窗口，从最前到最后排序（不包括我们自己的猫窗口）
    static func visibleWindows() -> [WindowInfo] {
        Desk.hidingRoomWindows(cachedVisibleWindows())
    }

    private static func cachedVisibleWindows() -> [WindowInfo] {
        let now = CACurrentMediaTime()
        if now - cachedAt < cacheTTL, !cachedList.isEmpty {
            return cachedList
        }
        if !cachedList.isEmpty {
            refreshVisibleWindowsAsync()
            return cachedList
        }
        let fresh = fetchVisibleWindows(primaryHeight: NSScreen.screens.first?.frame.height ?? 0)
        cachedList = fresh
        cachedAt = now
        return fresh
    }

    static func refreshVisibleWindowsAsync() {
        let now = CACurrentMediaTime()
        guard !isRefreshing, now - cachedAt >= cacheTTL else { return }
        isRefreshing = true
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        scanQueue.async {
            let fresh = fetchVisibleWindows(primaryHeight: primaryHeight)
            Task { @MainActor in
                cachedList = fresh
                cachedAt = CACurrentMediaTime()
                isRefreshing = false
            }
        }
    }

    nonisolated private static func fetchVisibleWindows(primaryHeight: CGFloat) -> [WindowInfo] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let raw = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return [] }
        return raw.compactMap { parse($0, primaryHeight: primaryHeight) }.filter { $0.ownerPID != myPID }
    }

    /// 只查一个窗口（比查整个列表便宜很多，猫趴在窗口上时每帧都要查）
    static func window(id: CGWindowID) -> WindowInfo? {
        guard let raw = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]] else { return nil }
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        return raw.compactMap { parse($0, primaryHeight: primaryHeight) }.first { $0.id == id }
    }

    /// 点 p 有没有被 list 里排在 index 之前（也就是更靠前）的窗口挡住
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

    /// 哪些屏幕正被"最前面的 App"全屏占着（包括原生全屏和铺满屏幕的游戏窗口）
    static func fullscreenScreens() -> [NSScreen] {
        guard let front = NSWorkspace.shared.frontmostApplication,
              front.processIdentifier != myPID else { return [] }
        let pid = front.processIdentifier
        let windows = visibleWindows().filter { $0.ownerPID == pid && $0.layer >= 0 && $0.alpha > 0.05 }
        return NSScreen.screens.filter { screen in
            let f = screen.frame
            // 带"刘海"的 MacBook 上，全屏窗口不会盖住最上面菜单栏那一条（比如 1512×949 而不是 1512×982）。
            // 所以判断标准是：横向铺满、贴着屏幕底边、顶部至少到菜单栏下沿。
            let topBar = max(f.maxY - screen.visibleFrame.maxY, screen.safeAreaInsets.top)
            return windows.contains { w in
                abs(w.frame.minX - f.minX) <= 1 && abs(w.frame.maxX - f.maxX) <= 1
                    && abs(w.frame.minY - f.minY) <= 1 && w.frame.maxY >= f.maxY - topBar - 1
            }
        }
    }

    // MARK: - 私有工具

    nonisolated private static func parse(_ d: [String: Any], primaryHeight: CGFloat) -> WindowInfo? {
        guard let number = d[kCGWindowNumber as String] as? Int,
              let pid = d[kCGWindowOwnerPID as String] as? Int,
              let boundsDict = d[kCGWindowBounds as String] as? NSDictionary,
              let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary)
        else { return nil }
        return WindowInfo(id: CGWindowID(number),
                          ownerPID: pid_t(pid),
                          layer: d[kCGWindowLayer as String] as? Int ?? 0,
                          alpha: d[kCGWindowAlpha as String] as? Double ?? 1,
                          isOnScreen: d[kCGWindowIsOnscreen as String] as? Bool ?? false,
                          frame: toCocoa(bounds, primaryHeight: primaryHeight))
    }

    /// CoreGraphics 的窗口坐标原点在主屏幕"左上角"、y 向下；
    /// AppKit (Cocoa) 的原点在主屏幕"左下角"、y 向上。这里做换算。
    nonisolated private static func toCocoa(_ r: CGRect, primaryHeight: CGFloat) -> CGRect {
        return CGRect(x: r.minX, y: primaryHeight - r.maxY, width: r.width, height: r.height)
    }

}
#endif
