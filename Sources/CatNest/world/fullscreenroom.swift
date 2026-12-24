#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif

// 全屏小屋：一个铺满屏幕的无边框窗口，画一间温馨的像素小屋（墙纸、大窗户、地毯、地板）。
// 它就是一扇普通窗口：别的 App 的窗口可以叠在它上面，点一下小屋露出来的地方它又回到前面。
// 宠物照样住在自己的小窗口里，踩着小屋的地板走。
// 窗外的天色跟着真实时间变（清晨、白天、傍晚、夜里有星星），所以一分钟才看一次要不要重画。
// 按 Esc、点右上角的"退出"、或者在菜单里再点一次，就关掉。

/// 窗外的天色
enum SkyPhase: Equatable, CaseIterable {
    case dawn, day, sunset, night

    /// 几点几分是什么天色：5 点到 7 点清晨，7 点到 17 点半白天，17 点半到 19 点半傍晚，其余是夜里
    static func at(hour: Int, minute: Int) -> SkyPhase {
        let m = hour * 60 + minute
        if m >= 300 && m < 420 { return .dawn }
        if m >= 420 && m < 1050 { return .day }
        if m >= 1050 && m < 1170 { return .sunset }
        return .night
    }

    static func now(_ date: Date = Date()) -> SkyPhase {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return at(hour: c.hour ?? 12, minute: c.minute ?? 0)
    }
}

/// 小屋的颜色：墙纸、木头、地毯跟着主题（themes.swift）变，天空跟着时间变
struct RoomColors {
    var wall: UInt32
    var wallStripe: UInt32
    var wallDot: UInt32
    var wood: UInt32
    var woodDark: UInt32
    var woodLight: UInt32
    var cloth: UInt32
    var clothDark: UInt32
    var rug: UInt32
    var rugDark: UInt32
    var rugTrim: UInt32
    var skyTop: UInt32
    var skyBottom: UInt32
    var hill: UInt32
    var hillDark: UInt32
    var sun: UInt32

    /// 墙纸上的小花样：一个花样由哪几格组成。每种主题不一样
    static func motif(_ theme: RoomTheme) -> [(x: Int, y: Int)] {
        switch theme {
        case .christmas: return [(0, 0), (-1, 0), (1, 0), (0, 1), (0, -1)]              // 雪花
        case .sakura: return [(-1, 0), (1, 0), (0, 1), (0, -1)]                           // 花瓣
        case .ocean: return [(-2, 0), (-1, 1), (0, 0), (1, 1), (2, 0)]                    // 波浪
        case .inkBamboo: return [(0, 0), (0, 1), (0, 2), (1, 2)]                          // 竹叶
        default: return [(0, 0)]                                                            // 小圆点
        }
    }

    static func make(theme: RoomTheme, phase: SkyPhase) -> RoomColors {
        var c = RoomColors(wall: 0xF2E3C6, wallStripe: 0xEAD6B2, wallDot: 0xE0C79C,
                           wood: 0xB07A4F, woodDark: 0x7E5131, woodLight: 0xD29A68,
                           cloth: 0xE8D7B0, clothDark: 0xB8A27A,
                           rug: 0xC9544D, rugDark: 0xA23F3A, rugTrim: 0xF2C14E,
                           skyTop: 0x6FB7F0, skyBottom: 0xBFE4FA, hill: 0x8CCB7A, hillDark: 0x6CB264, sun: 0xFFE066)
        // 木头和布的颜色直接用主题里的
        for (ink, rgb) in theme.paletteOverrides {
            let hex = rgb.hex
            switch ink {
            case .wood: c.wood = hex
            case .woodDark: c.woodDark = hex
            case .woodLight: c.woodLight = hex
            case .cloth: c.cloth = hex
            case .clothDark: c.clothDark = hex
            case .knob: c.rugTrim = hex
            default: break
            }
        }
        switch theme {
        case .classicWood: break
        case .inkBamboo:
            c.wall = 0xE6EDE0; c.wallStripe = 0xD9E3D1; c.wallDot = 0xB9CBB0
            c.rug = 0x6E8F6A; c.rugDark = 0x4F6E4C
        case .pastelStudio:
            c.wall = 0xFBE7EC; c.wallStripe = 0xF5D8E0; c.wallDot = 0xE9BFCB
            c.rug = 0x9FC6E8; c.rugDark = 0x7AA7CF
        case .nightLantern:
            c.wall = 0x5A4655; c.wallStripe = 0x524050; c.wallDot = 0x6E5868
            c.rug = 0x8C3B3B; c.rugDark = 0x6B2B2B
        case .christmas:
            c.wall = 0x3F6B52; c.wallStripe = 0x396249; c.wallDot = 0xE9DFC8
            c.rug = 0xB93A3A; c.rugDark = 0x8F2A2A
        case .sakura:
            c.wall = 0xFFF1F3; c.wallStripe = 0xFDE6EA; c.wallDot = 0xF4A9BC
            c.rug = 0xE58CA3; c.rugDark = 0xC46C85
        case .ocean:
            c.wall = 0xCFE9F2; c.wallStripe = 0xC2E1EC; c.wallDot = 0x86BFD6
            c.rug = 0x2F7FA3; c.rugDark = 0x22627F
        case .starryNight:
            c.wall = 0x2E2D55; c.wallStripe = 0x29284D; c.wallDot = 0xF2DF8E
            c.rug = 0x6A4FA0; c.rugDark = 0x4F3A7C
        }
        switch phase {
        case .dawn:
            c.skyTop = 0x8FA9DC; c.skyBottom = 0xF7C6A3; c.hill = 0x8A86A8; c.hillDark = 0x6C6890; c.sun = 0xFFD98A
        case .day:
            break
        case .sunset:
            c.skyTop = 0x6B5BA8; c.skyBottom = 0xF59A5B; c.hill = 0x6E5A80; c.hillDark = 0x54446A; c.sun = 0xFF8C42
        case .night:
            c.skyTop = 0x0E1633; c.skyBottom = 0x2A3466; c.hill = 0x1E2A4A; c.hillDark = 0x16203A; c.sun = 0xF4F1D0
        }
        return c
    }
}

extension RGB {
    /// 变回 0xRRGGBB
    var hex: UInt32 {
        let (r, g, b) = bytes
        return UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b)
    }
}

/// 两个颜色按 t（0...1）混合
func mixHex(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
    let k = min(max(t, 0), 1)
    func ch(_ shift: UInt32) -> UInt32 {
        let x = Double((a >> shift) & 0xFF), y = Double((b >> shift) & 0xFF)
        return UInt32((x + (y - x) * k).rounded()) << shift
    }
    return ch(16) | ch(8) | ch(0)
}

#if canImport(AppKit) && !WINSHIM
/// Mac 上的小屋窗口：要能接收键盘（Esc），所以允许成为"键盘焦点窗口"
private final class RoomWindow: NSWindow {
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onEscape?() } else { super.keyDown(with: event) }
    }
    override func cancelOperation(_ sender: Any?) { onEscape?() }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}
#endif

/// 全屏小屋的窗口
@MainActor
final class FullscreenRoomController {
    /// 窗口层级：和普通窗口一样（0），所以能被别的窗口盖住；宠物（3 起）在它上面
    static let level = NSWindow.Level(rawValue: 0)

    var onExit: (@MainActor () -> Void)?
    private let window: NSWindow
    private let view: RoomView
    private var timer: Timer?
    private var keyMonitor: Any?
    let screenFrame: CGRect
    /// 什么时候打开的（刚打开的一小会儿里，别的 App 还在前台，不算"你切走了"）
    private(set) var openedAt = Date.distantFuture

    init(screen: NSScreen, theme: RoomTheme) {
        screenFrame = screen.frame
        #if canImport(AppKit) && !WINSHIM
        let frame = screen.frame                // Mac：整块屏幕（菜单栏和 Dock 本来就在更高的层，照样看得见、点得到）
        #else
        let frame = screen.visibleFrame         // Windows：不盖住任务栏，托盘图标一直点得到
        #endif
        view = RoomView(frame: NSRect(origin: .zero, size: frame.size))
        view.floorLine = screen.visibleFrame.minY - frame.minY
        view.topInset = frame.maxY - screen.visibleFrame.maxY
        let dockMid = DockLocator.dockFrame().map { $0.midX - frame.minX }
        view.windowCenterX = dockMid ?? frame.width / 2
        view.theme = theme
        #if canImport(AppKit) && !WINSHIM
        let w = RoomWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window = w
        #else
        window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        #endif
        window.level = Self.level
        window.isOpaque = true
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.ignoresMouseEvents = false
        window.contentView = view
        window.setFrame(frame, display: false)
        view.onExit = { [weak self] in self?.onExit?() }
        #if canImport(AppKit) && !WINSHIM
        w.onEscape = { [weak self] in self?.onExit?() }
        #endif
    }

    /// 屏幕坐标里，大窗户正中间的 x（宠物会凑过去看窗外）
    var windowCenterX: CGFloat { window.frame.minX + view.windowRect.midX }

    func show() {
        openedAt = Date()
        view.refreshSky()
        #if canImport(AppKit) && !WINSHIM
        NSApp.activate(ignoringOtherApps: true)        // 要收到 Esc，得先到前台
        window.makeKeyAndOrderFront(nil)
        // 万一键盘焦点不在小屋上（比如点了菜单）：App 在前台时按 Esc 也能关
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event }
            MainActor.assumeIsolated { self?.onExit?() }
            return nil
        }
        #else
        window.orderFrontRegardless()
        #endif
        // 天色变得很慢：一分钟看一次就够了，没变就不重画
        timer = makeTimer(60, tolerance: 10) { [weak self] in self?.view.refreshSky() }
    }

    func close() {
        timer?.invalidate()
        timer = nil
        if let m = keyMonitor { NSEvent.removeMonitor(m) }
        keyMonitor = nil
        window.orderOut(nil)
    }

    func apply(decor: Set<RoomDecor>) { view.decor = decor }

    func apply(theme: RoomTheme) {
        view.theme = theme
    }

    /// 测试用：直接拿到画面
    var roomView: NSView { view }
}

/// 小屋的画面。原点在左下角（y 向上），这样地板就在最下面。所有东西都按 u 对齐，看起来是一格一格的像素
final class RoomView: NSView {
    var theme: RoomTheme = .classicWood { didSet { needsDisplay = true } }
    /// 摆出来的装饰（见 RoomDecor.swift）
    var decor: Set<RoomDecor> = [] { didSet { if decor != oldValue { needsDisplay = true } } }
    var floorLine: CGFloat = 0          // 宠物脚踩的那条线（离窗口底边多高）
    var topInset: CGFloat = 0           // 最上面被菜单栏占掉的高度
    var windowCenterX: CGFloat = 400    // 大窗户的中心（窗口坐标）
    var onExit: (() -> Void)?

    /// 现在画的是什么时候的天（变了才重画）
    private(set) var phase = SkyPhase.day
    private var sunStep = -1
    /// 测试用：固定一个时间
    var fixedDate: Date?

    private var u: CGFloat { max(4, CatCanvas.pixelSize * 2) }

    override var isFlipped: Bool { false }
    override var isOpaque: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// 看看天色变了没有，变了就重画（太阳每 10 分钟挪一格）
    /// 返回 true = 变了、要重画
    @discardableResult
    func refreshSky() -> Bool {
        let date = fixedDate ?? Date()
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let newPhase = SkyPhase.at(hour: c.hour ?? 12, minute: c.minute ?? 0)
        let step = ((c.hour ?? 12) * 60 + (c.minute ?? 0)) / 10
        if newPhase != phase || step != sunStep {
            phase = newPhase
            sunStep = step
            needsDisplay = true
            return true
        }
        return false
    }

    // MARK: 排版

    /// 地板最上沿（墙和地板相接的地方）：脚下那条线再往上一截
    private var floorTop: CGFloat { snap(floorLine + 11 * u) }

    /// 大窗户
    var windowRect: NSRect {
        let w = snap(min(bounds.width * 0.42, 110 * u))
        let top = bounds.height - topInset - 10 * u
        let bottom = floorTop + 26 * u
        let h = snap(max(16 * u, min(top - bottom, w * 0.62)))
        let x = snap(clamp(windowCenterX - w / 2, 20 * u, bounds.width - w - 20 * u))
        return NSRect(x: x, y: snap(bottom), width: w, height: h)
    }

    /// 右上角留给"退出"按钮的宽度
    static let exitWidth: CGFloat = 150

    /// 右上角的"退出"按钮
    var exitRect: NSRect {
        NSRect(x: bounds.width - Self.exitWidth, y: bounds.height - topInset - 58, width: 132, height: 38)
    }

    private func snap(_ v: CGFloat) -> CGFloat { (v / u).rounded() * u }

    // MARK: 画

    override func draw(_ dirtyRect: NSRect) {
        let c = RoomColors.make(theme: theme, phase: phase)
        drawWall(c)
        drawFloor(c)
        drawRug(c)
        drawWindow(c)
        drawCurtains(c)
        drawShelf(c)
        drawPlant(c)
        drawDecor(glowing: false)
        if phase == .night {
            // 夜里屋里暗一点（窗户除外，星星要亮）
            shade(except: windowRect.insetBy(dx: -u, dy: -u), color: NSColor(rgb: 0x141833).withAlphaComponent(0.32))
            drawLampGlow()
        } else if phase != .day {
            shade(except: .zero, color: NSColor(rgb: 0xFF9A5C).withAlphaComponent(0.07))
        }
        drawDecor(glowing: true)                // 会发光的（彩灯、壁炉、圣诞树）夜里也亮着
        drawExit()
    }

    private func fill(_ r: NSRect, _ hex: UInt32) {
        NSColor(rgb: hex).setFill()
        r.fill()
    }

    private func drawWall(_ c: RoomColors) {
        let b = bounds
        fill(NSRect(x: 0, y: floorTop, width: b.width, height: b.height - floorTop), c.wall)
        // 竖条纹墙纸 + 小圆点
        let stripeW = 4 * u
        var x: CGFloat = 0
        var i = 0
        while x < b.width {
            if i % 2 == 0 { fill(NSRect(x: x, y: floorTop, width: stripeW, height: b.height - floorTop), c.wallStripe) }
            x += stripeW
            i += 1
        }
        let motif = RoomColors.motif(theme)
        let wide: CGFloat = motif.count > 1 ? 16 * u : 8 * u        // 花样大一点就摆疏一点
        var row = 0
        var y = floorTop + 18 * u
        while y < b.height {
            var dx: CGFloat = 2 * u + (row % 2 == 0 ? 0 : wide / 2)
            while dx < b.width {
                for m in motif { fill(NSRect(x: dx + CGFloat(m.x) * u, y: y + CGFloat(m.y) * u, width: u, height: u), c.wallDot) }
                dx += wide
            }
            y += motif.count > 1 ? 9 * u : 6 * u
            row += 1
        }
        // 护墙板：地板上面一截木板
        let panelTop = floorTop + 14 * u
        fill(NSRect(x: 0, y: floorTop, width: b.width, height: panelTop - floorTop), c.woodLight)
        fill(NSRect(x: 0, y: panelTop, width: b.width, height: u), c.woodDark)            // 压条
        fill(NSRect(x: 0, y: panelTop - u, width: b.width, height: u), c.wood)
        var px: CGFloat = 4 * u
        while px < b.width {
            fill(NSRect(x: px, y: floorTop + 2 * u, width: u, height: 10 * u), c.wood)     // 一块块木板的缝
            px += 16 * u
        }
        fill(NSRect(x: 0, y: floorTop, width: b.width, height: 2 * u), c.woodDark)        // 踢脚线
    }

    private func drawFloor(_ c: RoomColors) {
        let b = bounds
        fill(NSRect(x: 0, y: 0, width: b.width, height: floorTop), c.wood)
        // 一排排地板：横缝 + 错开的竖缝
        var y = floorTop - 3 * u
        var row = 0
        while y > 0 {
            fill(NSRect(x: 0, y: y, width: b.width, height: u), c.woodDark)
            var x: CGFloat = row % 2 == 0 ? 6 * u : 18 * u
            while x < b.width {
                fill(NSRect(x: x, y: y - 3 * u, width: u, height: 3 * u), c.woodDark)
                fill(NSRect(x: x + u, y: y - u, width: 6 * u, height: u), c.woodLight)     // 一点高光
                x += 24 * u
            }
            y -= 4 * u
            row += 1
        }
    }

    private func drawRug(_ c: RoomColors) {
        let w = snap(min(bounds.width * 0.5, 120 * u))
        let x = snap(clamp(windowRect.midX - w / 2, 2 * u, bounds.width - w - 2 * u))
        let h = snap(max(5 * u, (floorTop - floorLine) * 0.75))
        let y = snap(max(u, floorLine - h * 0.35))
        let r = NSRect(x: x, y: y, width: w, height: h)
        // 圆角：四个角各切一格
        fill(NSRect(x: r.minX + u, y: r.minY, width: r.width - 2 * u, height: r.height), c.rugTrim)
        fill(NSRect(x: r.minX, y: r.minY + u, width: r.width, height: r.height - 2 * u), c.rugTrim)
        let inner = r.insetBy(dx: 2 * u, dy: u)
        fill(inner, c.rug)
        // 花纹：中间一条、两边的小菱形
        fill(NSRect(x: inner.minX + 2 * u, y: inner.midY - u / 2, width: inner.width - 4 * u, height: u), c.rugDark)
        var dx = inner.minX + 4 * u
        while dx < inner.maxX - 4 * u {
            fill(NSRect(x: dx, y: inner.midY + u, width: u, height: u), c.rugTrim)
            fill(NSRect(x: dx, y: inner.midY - 2 * u, width: u, height: u), c.rugTrim)
            dx += 6 * u
        }
        // 流苏
        var fx = r.minX + u
        while fx < r.maxX - u {
            fill(NSRect(x: fx, y: r.minY - u, width: u, height: u), c.rugTrim)
            fill(NSRect(x: fx, y: r.maxY, width: u, height: u), c.rugTrim)
            fx += 2 * u
        }
    }

    private func drawWindow(_ c: RoomColors) {
        let r = windowRect
        // 天空：从上到下分成几条色带（像素风的渐变）
        let bands = 8
        let bandH = r.height / CGFloat(bands)
        for i in 0..<bands {
            let t = Double(i) / Double(bands - 1)
            fill(NSRect(x: r.minX, y: r.maxY - bandH * CGFloat(i + 1), width: r.width, height: bandH + 1), mixHex(c.skyTop, c.skyBottom, t))
        }
        if phase == .night { drawStars(in: r) }
        drawSun(in: r, c)
        if phase == .day || phase == .dawn { drawCloud(at: NSPoint(x: r.minX + r.width * 0.62, y: r.maxY - r.height * 0.3), c) }
        // 远处的两层小山
        drawHills(in: r, color: c.hill, height: 0.28, step: 7)
        drawHills(in: r, color: c.hillDark, height: 0.16, step: 5)
        // 窗框：外框、十字窗棂、下面的窗台
        let f = 2 * u
        fill(NSRect(x: r.minX - f, y: r.minY - f, width: r.width + 2 * f, height: f), c.woodDark)
        fill(NSRect(x: r.minX - f, y: r.maxY, width: r.width + 2 * f, height: f), c.woodDark)
        fill(NSRect(x: r.minX - f, y: r.minY, width: f, height: r.height), c.woodDark)
        fill(NSRect(x: r.maxX, y: r.minY, width: f, height: r.height), c.woodDark)
        fill(NSRect(x: snap(r.midX - u / 2), y: r.minY, width: u, height: r.height), c.wood)
        fill(NSRect(x: r.minX, y: snap(r.minY + r.height * 0.55), width: r.width, height: u), c.wood)
        fill(NSRect(x: r.minX - 4 * u, y: r.minY - f - 2 * u, width: r.width + 8 * u, height: 2 * u), c.wood)     // 窗台
        fill(NSRect(x: r.minX - 4 * u, y: r.minY - f - 2 * u, width: r.width + 8 * u, height: u / 2), c.woodDark)
        // 玻璃上的一道反光
        let glare = NSColor.white.withAlphaComponent(phase == .night ? 0.08 : 0.22)
        glare.setFill()
        NSRect(x: r.minX + 3 * u, y: r.maxY - 6 * u, width: u, height: 3 * u).fill()
        NSRect(x: r.minX + 4 * u, y: r.maxY - 4 * u, width: u, height: u).fill()
    }

    /// 星星：位置每次都一样（用固定的"随机数"），一闪一闪靠两种颜色
    private func drawStars(in r: NSRect) {
        var seed: UInt64 = 0x2545F491
        func next() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((seed >> 33) % 10_000) / 10_000
        }
        let count = Int(r.width * r.height / (u * u * 40))
        for i in 0..<max(12, min(count, 120)) {
            let x = snap(r.minX + next() * (r.width - u))
            let y = snap(r.minY + r.height * 0.3 + next() * (r.height * 0.7 - u))
            fill(NSRect(x: x, y: y, width: u, height: u), i % 3 == 0 ? 0xFFE9A6 : 0xFFFFFF)
            if i % 7 == 0 {                     // 大一点的星星：十字形
                fill(NSRect(x: x - u, y: y, width: u, height: u), 0xBFC8E8)
                fill(NSRect(x: x + u, y: y, width: u, height: u), 0xBFC8E8)
                fill(NSRect(x: x, y: y - u, width: u, height: u), 0xBFC8E8)
                fill(NSRect(x: x, y: y + u, width: u, height: u), 0xBFC8E8)
            }
        }
    }

    /// 太阳（夜里是月亮）：按时间从左往右慢慢走
    private func drawSun(in r: NSRect, _ c: RoomColors) {
        let minutes = Double(max(0, sunStep)) * 10
        let t: Double
        switch phase {
        case .night: t = minutes >= 1170 ? (minutes - 1170) / 600 : (minutes + 270) / 600   // 19:30 到第二天 5:00
        default: t = (minutes - 300) / 870                                                  // 5:00 到 19:30
        }
        let k = CGFloat(min(max(t, 0.05), 0.95))
        let arc = CGFloat(sin(Double(k) * .pi))         // 中间最高，两头低
        let radius = 4 * u
        let cx = snap(r.minX + r.width * k)
        let cy = snap(r.minY + r.height * (0.32 + 0.5 * arc))
        let col = c.sun
        fill(NSRect(x: cx - radius, y: cy - u, width: radius * 2, height: u * 2), col)
        fill(NSRect(x: cx - radius + u, y: cy - radius + u, width: radius * 2 - 2 * u, height: radius * 2 - 2 * u), col)
        fill(NSRect(x: cx - u, y: cy - radius, width: u * 2, height: radius * 2), col)
        if phase == .night {                // 月亮：挖掉一块变成月牙
            fill(NSRect(x: cx, y: cy, width: u * 2, height: u * 2), mixHex(c.skyTop, c.skyBottom, 0.3))
            fill(NSRect(x: cx + u, y: cy - u, width: u * 2, height: u), mixHex(c.skyTop, c.skyBottom, 0.3))
        }
    }

    private func drawCloud(at p: NSPoint, _ c: RoomColors) {
        let x = snap(p.x), y = snap(p.y)
        let white: UInt32 = phase == .dawn ? 0xFCE3E0 : 0xFFFFFF
        fill(NSRect(x: x, y: y, width: 12 * u, height: 2 * u), white)
        fill(NSRect(x: x + 2 * u, y: y + 2 * u, width: 5 * u, height: 2 * u), white)
        fill(NSRect(x: x + 6 * u, y: y + 2 * u, width: 4 * u, height: u), white)
        fill(NSRect(x: x + 3 * u, y: y + 4 * u, width: 3 * u, height: u), white)
        fill(NSRect(x: x, y: y, width: 12 * u, height: u), mixHex(white, 0xC9D8EA, 0.5))
    }

    /// 一排高高低低的小山包
    private func drawHills(in r: NSRect, color: UInt32, height: CGFloat, step: Int) {
        var x = r.minX
        var i = 0
        while x < r.maxX {
            let wave = CGFloat((i * 37 + step * 11) % 5) / 4
            let h = snap(r.height * height * (0.6 + 0.4 * wave))
            fill(NSRect(x: x, y: r.minY, width: min(CGFloat(step) * u, r.maxX - x), height: h), color)
            x += CGFloat(step) * u
            i += 1
        }
    }

    private func drawCurtains(_ c: RoomColors) {
        let r = windowRect
        let w = 7 * u
        let top = r.maxY + 4 * u
        let bottom = r.minY - 4 * u
        fill(NSRect(x: r.minX - 6 * u, y: top, width: r.width + 12 * u, height: u), c.woodDark)     // 窗帘杆
        // 窗帘带一点地毯的颜色，跟墙纸分得开
        let cloth = mixHex(c.cloth, c.rug, 0.45)
        let clothDark = mixHex(c.clothDark, c.rugDark, 0.45)
        for left in [true, false] {
            let x = left ? r.minX - 5 * u : r.maxX - 2 * u
            fill(NSRect(x: x, y: bottom, width: w, height: top - bottom), cloth)
            var fx = x + u
            while fx < x + w - u {
                fill(NSRect(x: fx, y: bottom, width: u, height: top - bottom), clothDark)          // 褶子
                fx += 3 * u
            }
            fill(NSRect(x: x, y: snap(r.minY + r.height * 0.3), width: w, height: u), c.rugTrim)     // 绑带
        }
    }

    /// 右边墙上一块小搁板，上面放一个小相框
    private func drawShelf(_ c: RoomColors) {
        let x = snap(min(bounds.width - 30 * u, windowRect.maxX + 22 * u))
        guard x + 16 * u < bounds.width else { return }
        let y = snap(windowRect.midY)
        fill(NSRect(x: x, y: y, width: 16 * u, height: u), c.woodDark)
        fill(NSRect(x: x + 2 * u, y: y + u, width: 6 * u, height: 7 * u), c.woodDark)            // 相框
        fill(NSRect(x: x + 3 * u, y: y + 2 * u, width: 4 * u, height: 5 * u), 0xFFF4DF)
        fill(NSRect(x: x + 4 * u, y: y + 3 * u, width: 2 * u, height: 2 * u), c.rug)               // 小爱心一样的一点
        fill(NSRect(x: x + 10 * u, y: y + u, width: 3 * u, height: 3 * u), 0xE5677D)               // 一个毛线球
        fill(NSRect(x: x + 11 * u, y: y + 2 * u, width: u, height: u), 0xF6A3B2)
    }

    /// 左边墙角一盆绿植
    private func drawPlant(_ c: RoomColors) {
        let x = snap(max(6 * u, windowRect.minX - 34 * u))
        guard x > 2 * u else { return }
        let y = floorTop - u
        fill(NSRect(x: x, y: y, width: 8 * u, height: 6 * u), 0xC97B4A)        // 花盆
        fill(NSRect(x: x - u, y: y + 6 * u, width: 10 * u, height: u), 0xA35F36)
        let leaf: UInt32 = 0x6FBF5B, leafDark: UInt32 = 0x3E8A3A
        fill(NSRect(x: x + 3 * u, y: y + 7 * u, width: 2 * u, height: 10 * u), leafDark)
        fill(NSRect(x: x, y: y + 10 * u, width: 3 * u, height: 2 * u), leaf)
        fill(NSRect(x: x + 5 * u, y: y + 12 * u, width: 4 * u, height: 2 * u), leaf)
        fill(NSRect(x: x + u, y: y + 15 * u, width: 3 * u, height: 2 * u), leaf)
        fill(NSRect(x: x + 4 * u, y: y + 17 * u, width: 3 * u, height: 2 * u), leaf)
    }

    /// 夜里窗边一盏小灯的暖光
    private func drawLampGlow() {
        let r = windowRect
        let cx = snap(r.maxX + 12 * u)
        let y = floorTop
        for (i, a) in [0.10, 0.08, 0.06].enumerated() {
            NSColor(rgb: 0xFFC46B).withAlphaComponent(CGFloat(a)).setFill()
            let s = CGFloat(6 + i * 4) * u
            NSRect(x: cx - s, y: y + 6 * u, width: s * 2, height: s * 1.5).fill()
        }
        fill(NSRect(x: cx - u, y: y, width: 2 * u, height: 14 * u), 0x3A2A22)                     // 灯杆
        fill(NSRect(x: cx - 4 * u, y: y + 14 * u, width: 8 * u, height: 4 * u), 0xFFD98A)          // 灯罩
        fill(NSRect(x: cx - 3 * u, y: y + 18 * u, width: 6 * u, height: u), 0xE5B565)
    }

    /// 整个屋子罩一层颜色（except 那块不罩）
    private func shade(except hole: NSRect, color: NSColor) {
        color.setFill()
        let b = bounds
        guard hole.width > 0 else {
            b.fill()
            return
        }
        NSRect(x: 0, y: 0, width: b.width, height: hole.minY).fill()
        NSRect(x: 0, y: hole.maxY, width: b.width, height: b.height - hole.maxY).fill()
        NSRect(x: 0, y: hole.minY, width: hole.minX, height: hole.height).fill()
        NSRect(x: hole.maxX, y: hole.minY, width: b.width - hole.maxX, height: hole.height).fill()
    }

    private func drawExit() {
        let r = exitRect
        let k: CGFloat = 3
        NSColor(rgb: 0x2B2228).setFill()
        NSRect(x: r.minX + k, y: r.minY, width: r.width - 2 * k, height: r.height).fill()
        NSRect(x: r.minX, y: r.minY + k, width: r.width, height: r.height - 2 * k).fill()
        let inner = r.insetBy(dx: k, dy: k)
        NSColor(rgb: pressed ? 0xF2C97A : 0xFFE2A8).setFill()
        inner.fill()
        if !pressed {
            NSColor(rgb: 0xE5B565).setFill()
            NSRect(x: inner.minX, y: inner.minY, width: inner.width, height: k).fill()
        }
        #if canImport(AppKit) && !WINSHIM
        let title = L10n.tr("✕ Leave (Esc)", "✕ 退出（Esc）", "✕ 退出（Esc）")
        #else
        let title = L10n.tr("✕ Leave room", "✕ 退出小屋", "✕ 退出小屋")
        #endif
        let t = NSAttributedString(string: title, attributes: [.font: InfoPanelView.font(14, .bold), .foregroundColor: NSColor(rgb: 0x4A3020)])
        let s = t.size()
        t.draw(at: NSPoint(x: r.midX - s.width / 2, y: r.midY - s.height / 2 + (pressed ? -1 : 1)))
    }

    /// 买来的装饰。每样东西的位置跟着大窗户走，屏幕太窄放不下就不画
    private func drawDecor(glowing: Bool) {
        guard !decor.isEmpty else { return }
        let palette = Palette(coat: Coat(base: .orange, tabby: false, whiteSpotting: 0)).with(theme.paletteOverrides)
        for d in RoomDecor.allCases where decor.contains(d) && d.glows == glowing {
            let g = d.draw()
            if d == .stringLights {             // 彩灯：沿着天花板一段一段接过去
                var x: CGFloat = 0
                while x < bounds.width {
                    paint(g, x: x, y: snap(bounds.height - topInset) - CGFloat(g.height) * u, palette)
                    x += CGFloat(g.width) * u
                }
                continue
            }
            let r = windowRect, w = CGFloat(g.width) * u
            let x: CGFloat, y: CGFloat
            switch d {
            case .fireplace: (x, y) = (r.minX - 25 * u, floorTop - u)
            case .bookshelf: (x, y) = (r.minX - 60 * u, floorTop - u)
            case .christmasTree: (x, y) = (r.maxX + 18 * u, floorTop - 2 * u)
            case .gallery: (x, y) = (r.minX - 36 * u, r.midY - 4 * u)
            case .stringLights: continue
            }
            guard x >= 0, x + w <= bounds.width else { continue }
            paint(g, x: snap(x), y: snap(y), palette)
        }
    }

    /// 把一张像素图按墙上的格子画出来（左下角在 x, y）
    private func paint(_ g: PixelGrid, x: CGFloat, y: CGFloat, _ palette: Palette) {
        for gy in 0..<g.height {
            var gx = 0
            while gx < g.width {
                let ink = g[gx, gy], start = gx
                repeat { gx += 1 } while gx < g.width && g[gx, gy] == ink      // 同一行同颜色的连着画
                if ink != .clear {
                    fill(NSRect(x: x + CGFloat(start) * u, y: y + CGFloat(gy) * u, width: CGFloat(gx - start) * u, height: u), palette.color(ink).hex)
                }
            }
        }
    }

    // MARK: 鼠标

    private var pressed = false

    override func mouseDown(with event: NSEvent) {
        pressed = exitRect.contains(convert(event.locationInWindow, from: nil))
        if pressed { needsDisplay = true } else { window?.orderFrontRegardless() }      // 被别的窗口盖住一部分时，点一下就回到前面
    }

    override func mouseUp(with event: NSEvent) {
        let hit = exitRect.contains(convert(event.locationInWindow, from: nil))
        let was = pressed
        pressed = false
        needsDisplay = true
        if was && hit { onExit?() }
    }

    override func rightMouseDown(with event: NSEvent) {}
}

// MARK: - 开关

extension AppDelegate {
    var isRoomOpen: Bool { fullscreenRoom != nil }

    /// 菜单里的"全屏小屋"开关
    func roomMenuAction() -> MenuAction {
        MenuAction(title: L10n.tr("Fullscreen Room", "全屏小屋", "全螢幕小屋"), checked: isRoomOpen,
                   enabled: !awaitingStarter, symbol: "house") { [unowned self] in
            self.toggleFullscreenRoom()
        }
    }

    func toggleFullscreenRoom() {
        if isRoomOpen { closeFullscreenRoom() } else { openFullscreenRoom() }
    }

    /// 小屋开在有 Dock 的那块屏幕上（柜子、碗都在那里）
    func roomScreen() -> NSScreen? {
        if let d = DockLocator.dockFrame(),
           let s = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: d.midX, y: d.midY)) }) {
            return s
        }
        return NSScreen.screens.first
    }

    func openFullscreenRoom() {
        guard !isRoomOpen, !awaitingStarter, let screen = roomScreen() else { return }
        if isPlaygroundOpen { closePlayground() }        // 两个只能开一个
        infoPanel.close()
        shop.close()
        let r = FullscreenRoomController(screen: screen, theme: save.activeTheme ?? .classicWood)
        r.onExit = { [unowned self] in self.closeFullscreenRoom() }
        r.apply(decor: shownDecor)
        fullscreenRoom = r
        Desk.roomFrame = screen.frame           // 地面变成小屋的地板（见 Terrain.swift）
        r.show()
        if save.userHidden { setUserHidden(false) }
        Log.debug("打开全屏小屋")
        loop.requestFrame()
        room.requestFrame()
        statusBar.refresh()
        after(1.2) { [weak self] in self?.gatherAtRoomWindow() }     // 大家先凑到窗边看看外面
    }

    func closeFullscreenRoom() {
        guard let r = fullscreenRoom else { return }
        r.close()
        fullscreenRoom = nil
        Desk.roomFrame = nil                    // 地面变回 Dock；走远了的宠物会自己走回来
        Log.debug("关上全屏小屋")
        checkFullscreen()
        loop.requestFrame()
        statusBar.refresh()
    }

    /// 别的 App 到了前台：它的窗口叠在小屋上面就行，小屋不用关。
    /// 只有它把整块屏幕全屏占了（看视频、玩游戏），才把小屋收起来（只在 Mac 上）
    func roomCheckFrontApp() {
        #if canImport(AppKit) && !WINSHIM
        guard let r = fullscreenRoom, Date().timeIntervalSince(r.openedAt) > 1.5,
              let front = NSWorkspace.shared.frontmostApplication,
              front.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              WindowScanner.fullscreenScreens().contains(where: { $0.frame == r.screenFrame }) else { return }
        closeFullscreenRoom()
        #endif
    }

    // MARK: - 凑到窗边看外面

    /// 猫的"好奇点"：小屋开着时，大窗户底下就是一个（见 Attraction.swift）
    func setupFullscreenRoom() {
        room.attractionSources.append { [weak self] in
            guard let self, let r = self.fullscreenRoom else { return [] }
            return [Attraction(id: "roomWindow", x: r.windowCenterX, kind: .watch, weight: 10)]
        }
    }

    /// 打开小屋时：闲着的宠物都走到窗户底下，看看外面
    func gatherAtRoomWindow() {
        guard let r = fullscreenRoom else { return }
        gatherPets(at: r.windowCenterX, spacing: 70, then: .look)
    }
}

/// 宠物们凑到一个地方以后做什么
enum GatherPose { case look, sit, sleep }

extension AppDelegate {
    /// 让闲着、在地上的宠物都走到 x 附近，一个挨一个排开。睡着的、正忙的不打扰
    func gatherPets(at x: CGFloat, spacing: CGFloat, then pose: GatherPose, includeBusy: Bool = false) {
        let now = CACurrentMediaTime()
        var slot = 0
        func offset() -> CGFloat {
            // 0, -1, +1, -2, +2 ... 个位置
            let n = (slot + 1) / 2
            let side: CGFloat = slot % 2 == 0 ? 1 : -1
            slot += 1
            return side * CGFloat(n) * spacing
        }
        for cat in cats where cat.isShowing && !cat.isLeaving && canBeCalled(cat, includeBusy: includeBusy) {
            let tx = x + offset()
            cat.dropPlans()
            cat.cleanupPlay()
            cat.walk(to: tx, now)
            // 走到了：面朝中间坐下（借用"好奇点"：到了以后坐着看它）
            cat.pendingAttraction = Attraction(id: "gather", x: x, kind: .watch, weight: 0, onVisit: { c in
                guard pose == .sleep else { return }
                // 到了以后它会先坐下；等它坐好，再躺下睡
                after(0.1) {
                    guard c.activity == .sitting || c.activity == .acting(.headTilt) || c.activity == .acting(.pawBat) else { return }
                    c.actQueue = []
                    c.setActivity(.sleeping, CACurrentMediaTime(), duration: .random(in: 90...150))
                    c.requestFrame()
                }
            })
        }
        for dog in dogs where !dog.isVisitor || includeBusy {
            guard dog.isAvailableForSocial || (includeBusy && !dog.isOut && dog.act != .dragged && dog.act != .falling) else { continue }
            let tx = x + offset()
            let act: Dog.Act
            switch pose {
            case .look: act = .headTilt
            case .sit: act = .wagSit
            case .sleep: act = .sleep
            }
            let duration: Double = pose == .sleep ? .random(in: 60...120) : 8
            dog.walkToSocial(x: tx, then: act, faceLeft: x < tx, duration: duration, now: now)
        }
        room.requestFrame()
    }

    /// 这只猫现在能不能被叫过来：在地上、没被拎着、没在吃、没在睡（includeBusy：在玩的也叫）
    func canBeCalled(_ cat: CatController, includeBusy: Bool) -> Bool {
        guard case .ground = cat.surface, !cat.inCondo else { return false }
        switch cat.activity {
        case .sitting, .licking, .loafing, .walking, .acting: return true
        case .playing, .rolling: return includeBusy
        default: return false
        }
    }
}
