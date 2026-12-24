#if !canImport(AppKit) || WINSHIM
import Foundation
#if canImport(QuartzCore)
import QuartzCore
#endif
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// =============================================================================
// WinKit 第二部分：屏幕、鼠标事件、视图、窗口、应用。
//
// 坐标约定跟 Mac 一模一样：单位是"点"，原点在主屏幕左下角，y 向上。
// Windows 的坐标（像素、原点在左上角、y 向下）只在 Backend 里出现，WinKit 和共用代码都看不到。
// =============================================================================

/// 后端需要的几个小类型（WinBackend.swift 和 WinStub.swift 都用）
typealias WinHandle = UInt                  // 窗口句柄（HWND 的数值）

enum WinMouse {
    case leftDown, leftUp, rightDown, moved, dragged, exited, scroll
}

enum WinSystemEvent {
    case willSleep, didWake, displayOff, displayOn, displaysChanged, foregroundChanged, endSession
    case trayClick
}

struct WinScreenInfo {
    var frame: CGRect           // 整块屏幕（点，Mac 坐标）
    var visible: CGRect         // 去掉任务栏以后
    var scale: CGFloat
}

/// 托盘菜单里的一项
struct WinMenuEntry {
    var id: Int                 // 0 = 分隔线
    var title: String
    var enabled = true
    var checked = false
    var bold = false
    var children: [WinMenuEntry] = []
    static let separator = WinMenuEntry(id: 0, title: "")
}

// MARK: - 屏幕

@MainActor
final class NSScreen {
    let frame: NSRect
    let visibleFrame: NSRect
    let backingScaleFactor: CGFloat

    init(_ info: WinScreenInfo) {
        frame = info.frame
        visibleFrame = info.visible
        backingScaleFactor = info.scale
    }

    private static var cache: [NSScreen] = []
    private static var cachedAt: CFTimeInterval = -100

    /// 所有屏幕，主屏幕（有任务栏的那块）排第一。查一次要问系统，所以缓存 2 秒
    static var screens: [NSScreen] {
        let now = CACurrentMediaTime()
        if now - cachedAt > 2 || cache.isEmpty {
            cache = Backend.screens().map(NSScreen.init)
            cachedAt = now
        }
        return cache
    }

    static var main: NSScreen? { screens.first }

    /// 显示器变了：下次重新查
    static func invalidate() { cachedAt = -100 }
}

// MARK: - 鼠标事件

@MainActor
final class NSEvent {
    enum EventType { case leftMouseDown, leftMouseUp, rightMouseDown, mouseMoved, leftMouseDragged, mouseExited, scrollWheel }

    struct EventTypeMask: OptionSet {
        let rawValue: Int
        static let leftMouseDown = EventTypeMask(rawValue: 1)
        static let leftMouseUp = EventTypeMask(rawValue: 2)
        static let rightMouseDown = EventTypeMask(rawValue: 4)
        static let mouseMoved = EventTypeMask(rawValue: 8)
        static let leftMouseDragged = EventTypeMask(rawValue: 16)
        static let scrollWheel = EventTypeMask(rawValue: 32)
        static let keyDown = EventTypeMask(rawValue: 64)    // 按键：Windows 版暂时不发（Esc 关商店只在 Mac 上有）

        static func of(_ t: EventType) -> EventTypeMask {
            switch t {
            case .leftMouseDown: return .leftMouseDown
            case .leftMouseUp: return .leftMouseUp
            case .rightMouseDown: return .rightMouseDown
            case .mouseMoved, .mouseExited: return .mouseMoved
            case .leftMouseDragged: return .leftMouseDragged
            case .scrollWheel: return .scrollWheel
            }
        }
    }

    let type: EventType
    let locationInWindow: NSPoint       // 窗口里的位置（点，原点在窗口左下角）
    weak var window: NSWindow?
    let scrollingDeltaY: CGFloat
    var keyCode: UInt16 { 0 }          // 只有键盘事件才有，鼠标事件永远是 0

    init(type: EventType, locationInWindow: NSPoint, window: NSWindow?, scrollingDeltaY: CGFloat = 0) {
        self.type = type
        self.locationInWindow = locationInWindow
        self.window = window
        self.scrollingDeltaY = scrollingDeltaY
    }

    /// 鼠标现在在屏幕上的位置
    static var mouseLocation: NSPoint { Backend.mouseLocation() }

    // "监听"：Mac 上用来实现"点面板外面就关掉"
    final class Monitor {
        let mask: EventTypeMask
        let global: ((NSEvent) -> Void)?
        let local: ((NSEvent) -> NSEvent?)?
        init(mask: EventTypeMask, global: ((NSEvent) -> Void)?, local: ((NSEvent) -> NSEvent?)?) {
            self.mask = mask
            self.global = global
            self.local = local
        }
    }

    static var monitors: [Monitor] = []

    /// 点到别的程序上时通知（Windows 上靠每隔一会儿看一眼鼠标按键实现，不装全局钩子）
    static func addGlobalMonitorForEvents(matching mask: EventTypeMask, handler: @escaping (NSEvent) -> Void) -> Any? {
        let m = Monitor(mask: mask, global: handler, local: nil)
        monitors.append(m)
        WinKit.updateClickWatch()
        return m
    }

    /// 点到我们自己的窗口上时，先通知这里
    static func addLocalMonitorForEvents(matching mask: EventTypeMask, handler: @escaping (NSEvent) -> NSEvent?) -> Any? {
        let m = Monitor(mask: mask, global: nil, local: handler)
        monitors.append(m)
        return m
    }

    /// nonisolated：面板的 deinit 里也会调用它（deinit 不在主线程的"隔离区"里，但实际都在主线程）
    nonisolated static func removeMonitor(_ m: Any) {
        MainActor.assumeIsolated {
            guard let m = m as? Monitor else { return }
            monitors.removeAll { $0 === m }
            WinKit.updateClickWatch()
        }
    }
}

final class NSTrackingArea {
    struct Options: OptionSet {
        let rawValue: Int
        static let mouseMoved = Options(rawValue: 1)
        static let mouseEnteredAndExited = Options(rawValue: 2)
        static let activeAlways = Options(rawValue: 4)
        static let inVisibleRect = Options(rawValue: 8)
        static let activeInActiveApp = Options(rawValue: 16)
    }
    let rect: NSRect
    let options: Options
    init(rect: NSRect, options: Options, owner: Any?, userInfo: [AnyHashable: Any]?) {
        self.rect = rect
        self.options = options
    }
}

// MARK: - 视图

@MainActor
class NSView {
    enum LayerContentsRedrawPolicy { case never, onSetNeedsDisplay, duringViewResize }

    var frame: NSRect
    var bounds: NSRect { NSRect(origin: .zero, size: frame.size) }
    weak var window: NSWindow?
    var wantsLayer = false
    var layerContentsRedrawPolicy: LayerContentsRedrawPolicy = .never
    private(set) var trackingAreas: [NSTrackingArea] = []

    /// 设成 true：这个视图下次空闲时重画
    var needsDisplay = false {
        didSet { if needsDisplay { window?.markDirty() } }
    }

    init(frame: NSRect) {
        self.frame = frame
    }

    required init?(coder: NSCoder) { fatalError("WinKit 不支持 storyboard") }

    /// 原点在左上角（true）还是左下角（false）
    var isFlipped: Bool { false }
    var isOpaque: Bool { false }

    func draw(_ dirtyRect: NSRect) {}

    func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    func mouseDown(with event: NSEvent) {}
    func mouseDragged(with event: NSEvent) {}
    func mouseUp(with event: NSEvent) {}
    func rightMouseDown(with event: NSEvent) {}
    func mouseMoved(with event: NSEvent) {}
    func mouseEntered(with event: NSEvent) {}
    func mouseExited(with event: NSEvent) {}
    func scrollWheel(with event: NSEvent) {}

    func updateTrackingAreas() {}
    func addTrackingArea(_ area: NSTrackingArea) { trackingAreas.append(area) }
    func removeTrackingArea(_ area: NSTrackingArea) { trackingAreas.removeAll { $0 === area } }

    /// 窗口坐标（原点在左下角）→ 这个视图的坐标
    func convert(_ p: NSPoint, from view: NSView?) -> NSPoint {
        isFlipped ? NSPoint(x: p.x, y: bounds.height - p.y) : p
    }

    func display() {
        needsDisplay = true
        WinKit.flush()
    }
}

// MARK: - 窗口

@MainActor
class NSWindow {
    struct StyleMask: OptionSet {
        let rawValue: Int
        static let borderless = StyleMask([])
        static let titled = StyleMask(rawValue: 1)
        static let nonactivatingPanel = StyleMask(rawValue: 128)
    }
    enum BackingStoreType { case buffered }
    struct Level: Equatable, Comparable {
        let rawValue: Int
        init(rawValue: Int) { self.rawValue = rawValue }
        static let normal = Level(rawValue: 0)
        static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
    }
    struct CollectionBehavior: OptionSet {
        let rawValue: Int
        static let canJoinAllSpaces = CollectionBehavior(rawValue: 1)
        static let stationary = CollectionBehavior(rawValue: 2)
        static let ignoresCycle = CollectionBehavior(rawValue: 4)
        static let fullScreenAuxiliary = CollectionBehavior(rawValue: 8)
    }
    enum AnimationBehavior { case none, `default` }

    let handle: WinHandle
    private(set) var frame: NSRect
    private(set) var isVisible = false
    var orderStamp = 0                  // 越大越靠前（同一层里，后 orderFront 的盖住先的）

    var contentView: NSView? {
        didSet {
            contentView?.window = self
            markDirty()
        }
    }
    var level = Level.normal {
        didSet { if isVisible && level != oldValue { WinKit.restack() } }
    }
    var alphaValue: CGFloat = 1 {
        didSet { if alphaValue != oldValue { markDirty() } }
    }
    var ignoresMouseEvents = false {
        didSet { if ignoresMouseEvents != oldValue { Backend.setClickThrough(handle, ignoresMouseEvents) } }
    }
    // 下面这些 Mac 上有用，Windows 上照收不误、什么也不做
    var isOpaque = false
    var backgroundColor: NSColor = .clear
    var hasShadow = false
    var collectionBehavior: CollectionBehavior = []
    var hidesOnDeactivate = false
    var isReleasedWhenClosed = false
    var isMovable = false
    var animationBehavior: AnimationBehavior = .none

    var canBecomeKey: Bool { false }
    var canBecomeMain: Bool { false }

    init(contentRect: NSRect, styleMask: StyleMask, backing: BackingStoreType, defer flag: Bool) {
        frame = contentRect
        handle = Backend.createWindow()
        WinKit.register(self)
    }

    func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    func setFrameOrigin(_ p: NSPoint) {
        guard p != frame.origin else { return }
        frame.origin = p
        if isVisible { Backend.moveWindow(handle, frame: frame) }
    }

    func setFrame(_ r: NSRect, display: Bool) {
        let resized = r.size != frame.size
        frame = r
        if resized {
            contentView?.frame = NSRect(origin: .zero, size: r.size)
            markDirty()
        } else if isVisible {
            Backend.moveWindow(handle, frame: frame)
        }
    }

    func setContentSize(_ s: NSSize) {
        setFrame(NSRect(origin: frame.origin, size: s), display: true)
    }

    /// 显示在最前面（不抢焦点）
    func orderFrontRegardless() {
        orderStamp = WinKit.nextStamp()
        if !isVisible {
            isVisible = true
            WinKit.render(self)             // 先画好再显示，免得闪一下空白
            Backend.setVisible(handle, true)
        }
        if level.rawValue <= 0 { Backend.raiseAsNormal(handle) }
        WinKit.restack()
    }

    func orderOut(_ sender: Any?) {
        guard isVisible else { return }
        isVisible = false
        Backend.setVisible(handle, false)
    }

    func close() { orderOut(nil) }

    /// Mac 上用来做淡入淡出动画；这里直接改
    func animator() -> Self { self }

    func markDirty() { WinKit.markDirty(self) }
}

@MainActor
class NSPanel: NSWindow {}

// MARK: - 猫、玩具住的透明小窗口（和 PetWindow.swift 里 Mac 版的接口一样）

@MainActor
final class PetPanel: NSPanel {
    /// 窗口层级：数字大的盖住数字小的
    enum Layer {
        static let toys = NSWindow.Level(rawValue: 3)        // 玩具、柜子
        static let cat = NSWindow.Level(rawValue: 4)         // 猫在玩具前面
        static let top = NSWindow.Level(rawValue: 5)         // 置物架
        static let held = NSWindow.Level(rawValue: 6)        // 被你拎着的玩具
        static let menu = NSWindow.Level(rawValue: 7)        // 右键弹出的信息面板
    }

    init(size: NSSize, level: NSWindow.Level) {
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        self.level = level
        ignoresMouseEvents = true           // 默认让点击穿透；鼠标移到东西上时再打开
    }
}

/// 按顺序画一组小图，把鼠标事件转交给 handler（和 Mac 版一样）
@MainActor
final class PixelView: NSView {
    weak var handler: PixelMouseHandler?
    var items: [DrawItem] = []
    var pixelScale = CatCanvas.pixelSize     // 一格像素画多大（全屏小屋里建筑会放大）

    override init(frame: NSRect) {
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { fatalError("PixelView 不支持从 storyboard 创建") }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current else { return }
        let ps = pixelScale
        for item in items {
            ctx.drawImage(item.image, in: NSRect(x: item.x * ps, y: item.y * ps,
                                                 width: CGFloat(item.image.width) * ps * item.scale,
                                                 height: CGFloat(item.image.height) * ps * item.scale),
                          alpha: item.alpha)
        }
    }

    override func mouseDown(with event: NSEvent) { handler?.pixelMouseDown(self, at: NSEvent.mouseLocation) }
    override func mouseDragged(with event: NSEvent) { handler?.pixelMouseDragged(self, to: NSEvent.mouseLocation) }
    override func mouseUp(with event: NSEvent) { handler?.pixelMouseUp(self, at: NSEvent.mouseLocation) }
    override func rightMouseDown(with event: NSEvent) { handler?.pixelRightMouseDown(self, with: event) }
    override func scrollWheel(with event: NSEvent) { handler?.pixelScroll(self, deltaY: event.scrollingDeltaY) }
}

// MARK: - 应用

@MainActor
protocol NSApplicationDelegate: AnyObject {
    func applicationDidFinishLaunching(_ notification: Notification)
    func applicationWillTerminate(_ notification: Notification)
}

@MainActor
final class NSApplication {
    enum ActivationPolicy { case regular, accessory, prohibited }

    static let shared = NSApplication()
    weak var delegate: NSApplicationDelegate?

    func setActivationPolicy(_ policy: ActivationPolicy) {}
    func activate(ignoringOtherApps flag: Bool) {}

    /// 退出：先让 AppDelegate 存档，再收掉托盘图标、结束程序
    func terminate(_ sender: Any?) {
        delegate?.applicationWillTerminate(Notification(name: Notification.Name("CatNestWillTerminate")))
        Backend.quit()
    }
}

@MainActor
var NSApp: NSApplication { NSApplication.shared }

// MARK: - 总调度：哪些窗口要重画、鼠标事件交给谁

@MainActor
enum WinKit {
    private final class WeakWindow {
        weak var window: NSWindow?
        init(_ w: NSWindow) { window = w }
    }

    private static var windows: [WinHandle: WeakWindow] = [:]
    private static var dirty: [WinHandle: WeakWindow] = [:]
    private static var stamp = 0
    private static var pressed: NSWindow?           // 按下左键时在哪个窗口（拖动、松手都交给它）
    private static var hovered: NSWindow?
    private static var clickWatch: Timer?
    private static var lastButtons = (left: false, right: false)

    static func register(_ w: NSWindow) { windows[w.handle] = WeakWindow(w) }
    static func window(for h: WinHandle) -> NSWindow? { windows[h]?.window }
    static func nextStamp() -> Int {
        stamp += 1
        return stamp
    }

    static func markDirty(_ w: NSWindow) { dirty[w.handle] = WeakWindow(w) }

    /// 把要重画的窗口都画好（Backend 在每次空闲、准备等下一条消息之前调用）
    static func flush() {
        guard !dirty.isEmpty else { return }
        let list = dirty.values.compactMap(\.window)
        dirty.removeAll()
        for w in list where w.isVisible { render(w) }
    }

    /// 画一个窗口：新建一块透明画布，让 contentView 画上去，再贴到屏幕上
    static func render(_ w: NSWindow) {
        guard let view = w.contentView else { return }
        let scale = Backend.scale
        let canvas = WinCanvas(width: Int((w.frame.width * scale).rounded()), height: Int((w.frame.height * scale).rounded()))
        let ctx = NSGraphicsContext(canvas: canvas, scale: scale, flipped: view.isFlipped, viewHeight: view.bounds.height)
        NSGraphicsContext.current = ctx
        view.draw(view.bounds)
        NSGraphicsContext.current = nil
        view.needsDisplay = false
        dirty[w.handle] = nil
        Backend.present(w.handle, canvas: ctx.canvas, frame: w.frame, alpha: w.alphaValue)
    }

    /// 按层级排好前后：层级高的在上；同一层里后显示的在上
    static func restack() {
        let shown = windows.values.compactMap(\.window).filter(\.isVisible)
            .filter { $0.level.rawValue > 0 }           // 0 = 普通窗口（全屏小屋）：不置顶，能被别的程序盖住
            .sorted { ($0.level.rawValue, $0.orderStamp) < ($1.level.rawValue, $1.orderStamp) }
        Backend.setTopmostOrder(shown.map(\.handle))
    }

    /// Backend 收到鼠标消息后调用。p = 鼠标在屏幕上的位置（点）
    static func dispatchMouse(_ h: WinHandle, _ kind: WinMouse, _ p: NSPoint, delta: CGFloat) {
        var target = window(for: h)
        if kind == .dragged || kind == .leftUp { target = pressed ?? target }
        guard let w = target, let view = w.contentView else { return }
        let local = NSPoint(x: p.x - w.frame.minX, y: p.y - w.frame.minY)
        func event(_ t: NSEvent.EventType) -> NSEvent {
            NSEvent(type: t, locationInWindow: local, window: w, scrollingDeltaY: delta)
        }
        /// 先问本地监听要不要拦下这个事件
        func passLocal(_ e: NSEvent) -> Bool {
            let mask = NSEvent.EventTypeMask.of(e.type)
            for m in NSEvent.monitors where m.mask.contains(mask) {
                if let handler = m.local, handler(e) == nil { return false }
            }
            return true
        }
        switch kind {
        case .leftDown:
            pressed = w
            let e = event(.leftMouseDown)
            if passLocal(e) { view.mouseDown(with: e) }
        case .dragged:
            view.mouseDragged(with: event(.leftMouseDragged))
        case .leftUp:
            pressed = nil
            view.mouseUp(with: event(.leftMouseUp))
        case .rightDown:
            let e = event(.rightMouseDown)
            if passLocal(e) { view.rightMouseDown(with: e) }
        case .moved:
            if hovered !== w {
                if let old = hovered, let ov = old.contentView { ov.mouseExited(with: event(.mouseExited)) }
                hovered = w
            }
            view.mouseMoved(with: event(.mouseMoved))
        case .exited:
            if hovered === w { hovered = nil }
            view.mouseExited(with: event(.mouseExited))
        case .scroll:
            view.scrollWheel(with: event(.scrollWheel))
        }
    }

    /// 有"点到别的程序上"的监听时，每 0.05 秒看一眼鼠标按键
    static func updateClickWatch() {
        let needed = NSEvent.monitors.contains { $0.global != nil }
        if needed, clickWatch == nil {
            lastButtons = Backend.mouseButtons()
            clickWatch = makeTimer(0.05) { checkOutsideClick() }
        } else if !needed {
            clickWatch?.invalidate()
            clickWatch = nil
        }
    }

    private static func checkOutsideClick() {
        let now = Backend.mouseButtons()
        defer { lastButtons = now }
        let leftPressed = now.left && !lastButtons.left
        let rightPressed = now.right && !lastButtons.right
        guard leftPressed || rightPressed else { return }
        // 点在我们自己的窗口上：那是本地事件，不算"点到别的程序"
        if let h = Backend.windowUnderMouse(), let w = window(for: h), w.isVisible { return }
        let t: NSEvent.EventType = leftPressed ? .leftMouseDown : .rightMouseDown
        let e = NSEvent(type: t, locationInWindow: NSEvent.mouseLocation, window: nil)
        for m in NSEvent.monitors where m.mask.contains(.of(t)) { m.global?(e) }
    }
}
#endif
