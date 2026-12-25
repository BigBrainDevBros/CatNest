#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 游乐场窗口的尺寸规则（纯计算，方便测试）
enum PlaygroundLayout {
    static let minSize = CGSize(width: 560, height: 380)
    /// 草地有几格高（宠物站在草地顶上）
    static let grassCells: CGFloat = 9

    /// 第一次打开：屏幕可用区域正中间偏下，宽 70%、高 55%（不小于最小尺寸，不超出屏幕）
    static func firstFrame(visible vf: CGRect) -> CGRect {
        let w = min(vf.width - 40, max(minSize.width, vf.width * 0.7))
        let h = min(vf.height - 40, max(minSize.height, vf.height * 0.55))
        return CGRect(x: vf.midX - w / 2, y: vf.minY + 24, width: w, height: h)
    }

    /// 窗口内容区（屏幕坐标）→ 宠物能走的地面：草地顶那一行，左右各留一点围栏
    static func floor(content c: CGRect, pixel ps: CGFloat) -> CGRect {
        let y = c.minY + grassCells * ps
        let inset = 2 * ps
        return CGRect(x: c.minX + inset, y: y, width: max(0, c.width - 2 * inset), height: max(0, c.maxY - y))
    }
}

#if canImport(AppKit) && !WINSHIM
/// 游乐场：一个能拖、能拉大小的像素小院子窗口。
/// 开着的时候所有宠物、建筑和玩具都搬进来（地面换成院子里的草地，见 Terrain.swift），桌面空出来；
/// 关上以后大家回到 Dock 上。
@MainActor
final class PlaygroundController: NSObject, NSWindowDelegate {
    /// 关窗口（点了左上角的红点）
    var onClose: (@MainActor () -> Void)?
    /// 挪了 / 改了大小：地面跟着变
    var onChange: (@MainActor () -> Void)?

    private let window: NSWindow
    private let view = PlaygroundView()

    init(screen: NSScreen) {
        let first = PlaygroundLayout.firstFrame(visible: screen.visibleFrame)
        window = NSWindow(contentRect: first, styleMask: [.titled, .closable, .resizable],
                          backing: .buffered, defer: false)
        super.init()
        window.title = L10n.tr("CatNest Playground", "CatNest 游乐场", "CatNest 遊樂場")
        window.isReleasedWhenClosed = false
        window.contentMinSize = PlaygroundLayout.minSize
        window.collectionBehavior = [.fullScreenNone, .managed]
        window.contentView = view
        window.delegate = self
        _ = window.setFrameAutosaveName("CatNestPlayground")       // 下次打开还在上次的位置、上次的大小
    }

    /// 院子里的地面（屏幕坐标）
    var floor: CGRect {
        let content = window.contentRect(forFrameRect: window.frame)
        return PlaygroundLayout.floor(content: content, pixel: CatCanvas.pixelSize)
    }

    func show() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private var closing = false

    /// 从代码里关（不再回调 onClose）。你点了红点时窗口已经在关了，不再关一次
    func close() {
        window.delegate = nil
        guard !closing else { return }
        closing = true
        window.orderOut(nil)
        window.close()
    }

    func windowDidMove(_ notification: Notification) { onChange?() }
    func windowDidResize(_ notification: Notification) { onChange?() }
    func windowWillClose(_ notification: Notification) {
        closing = true
        onClose?()
    }
}

/// 院子：天空、远处的小山、木栅栏、草地
final class PlaygroundView: NSView {
    override var isFlipped: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        let ps = CatCanvas.pixelSize
        let b = bounds
        let grassTop = PlaygroundLayout.grassCells * ps
        // 天空：上面深一点，下面浅一点（一条条像素色带）
        let skies: [UInt32] = [0x9FD4F5, 0xB3DDF7, 0xC9E8FA, 0xDDF2FC]
        let band = max(ps, (b.height - grassTop) / CGFloat(skies.count))
        for (i, c) in skies.enumerated() {
            NSColor(rgb: c).setFill()
            NSRect(x: 0, y: b.maxY - band * CGFloat(i + 1), width: b.width, height: band + 1).fill()
        }
        // 两朵云
        NSColor.white.setFill()
        for (cx, cy) in [(0.22, 0.78), (0.7, 0.86)] {
            let x = (b.width * cx / ps).rounded() * ps, y = (b.height * cy / ps).rounded() * ps
            NSRect(x: x, y: y, width: 14 * ps, height: 3 * ps).fill()
            NSRect(x: x + 3 * ps, y: y + 3 * ps, width: 7 * ps, height: 2 * ps).fill()
        }
        // 远处的小山：一排台阶一样的像素山
        NSColor(rgb: 0xA7D89A).setFill()
        var x: CGFloat = 0
        var i = 0
        while x < b.width {
            let h = CGFloat([10, 14, 18, 15, 11, 8, 12, 16][i % 8]) * ps
            NSRect(x: x, y: grassTop, width: 6 * ps, height: h).fill()
            x += 6 * ps
            i += 1
        }
        // 木栅栏
        NSColor(rgb: 0xD9A066).setFill()
        let fenceH = 12 * ps
        NSRect(x: 0, y: grassTop + 5 * ps, width: b.width, height: ps * 1.5).fill()
        NSRect(x: 0, y: grassTop + 9 * ps, width: b.width, height: ps * 1.5).fill()
        x = 2 * ps
        while x < b.width {
            NSRect(x: x, y: grassTop, width: 3 * ps, height: fenceH).fill()
            x += 14 * ps
        }
        // 草地：上面一条亮绿，下面泥土色，草尖一簇簇
        NSColor(rgb: 0x7CC35B).setFill()
        NSRect(x: 0, y: 0, width: b.width, height: grassTop).fill()
        NSColor(rgb: 0x5DA243).setFill()
        NSRect(x: 0, y: 0, width: b.width, height: 3 * ps).fill()
        NSColor(rgb: 0x9AD77A).setFill()
        x = ps
        i = 0
        while x < b.width {
            if i % 3 != 1 { NSRect(x: x, y: grassTop, width: ps, height: ps * CGFloat(1 + i % 2)).fill() }
            x += 5 * ps
            i += 1
        }
    }
}
#else
/// Windows 版没有游乐场窗口（菜单里也没有这一项）
@MainActor
final class PlaygroundController {}
#endif

extension AppDelegate {
    var isPlaygroundOpen: Bool { playground != nil }
    private static let playgroundKey = "CatNestPlaygroundOpen"

    /// 菜单里的"游乐场"开关（只有 Mac 有）
    func playgroundMenuAction() -> MenuAction? {
        #if canImport(AppKit) && !WINSHIM
        return MenuAction(title: L10n.tr("Playground Window", "游乐场窗口", "遊樂場視窗"), checked: isPlaygroundOpen,
                          enabled: !awaitingStarter, symbol: "rectangle.inset.filled.and.person.filled") { [unowned self] in
            if self.isPlaygroundOpen { self.closePlayground() } else { self.openPlayground() }
        }
        #else
        return nil
        #endif
    }

    /// 上次关 App 时游乐场开着：这次也打开
    func restorePlayground() {
        guard UserDefaults.standard.bool(forKey: Self.playgroundKey) else { return }
        after(0.5) { [weak self] in self?.openPlayground(remember: false) }
    }

    func openPlayground(remember: Bool = true) {
        #if canImport(AppKit) && !WINSHIM
        guard !isPlaygroundOpen, !awaitingStarter, let screen = roomScreen() else { return }
        if isRoomOpen {                     // 两个只能开一个：先等小屋退出全屏
            closeFullscreenRoom { [weak self] in self?.openPlayground(remember: remember) }
            return
        }
        let p = PlaygroundController(screen: screen)
        p.onClose = { [unowned self] in self.closePlayground() }
        p.onChange = { [unowned self] in self.playgroundMoved() }
        playground = p
        p.show()
        Desk.playgroundFloor = p.floor          // 地面换成院子里的草地（见 Terrain.swift）
        if save.userHidden { setUserHidden(false) }
        if remember { UserDefaults.standard.set(true, forKey: Self.playgroundKey) }
        Log.debug("打开游乐场")
        loop.requestFrame()
        room.requestFrame()
        statusBar.refresh()
        #endif
    }

    func closePlayground() {
        #if canImport(AppKit) && !WINSHIM
        guard let p = playground else { return }
        playground = nil
        p.close()
        Desk.playgroundFloor = nil              // 地面变回 Dock：大家会掉回 / 跳回 Dock 上
        UserDefaults.standard.set(false, forKey: Self.playgroundKey)
        Log.debug("关上游乐场")
        loop.requestFrame()
        room.requestFrame()
        statusBar.refresh()
        #endif
    }

    /// 窗口挪了 / 拉大拉小了：地面跟着变
    private func playgroundMoved() {
        #if canImport(AppKit) && !WINSHIM
        guard let p = playground else { return }
        Desk.playgroundFloor = p.floor
        loop.requestFrame()
        room.requestFrame()
        #endif
    }
}
