#if canImport(AppKit) && !WINSHIM
import AppKit

/// 一个透明、无边框、置顶、不抢焦点、出现在所有桌面空间的小窗口。
/// 猫、玩具、柜子、置物架都住在这种窗口里。
final class PetPanel: NSPanel {
    /// 窗口层级：数字大的盖住数字小的。普通窗口是 0。
    enum Layer {
        static let toys = NSWindow.Level(rawValue: 3)        // 玩具、柜子
        static let cat = NSWindow.Level(rawValue: 4)         // 猫在玩具前面
        static let top = NSWindow.Level(rawValue: 5)         // 置物架
        static let held = NSWindow.Level(rawValue: 6)        // 被你拎着的玩具（在置物架上面）
        static let menu = NSWindow.Level(rawValue: 7)        // 右键弹出的信息面板（最上面）
    }

    init(size: NSSize, level: NSWindow.Level) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel],   // 无边框 + 点它不会激活我们的 App
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        self.level = level
        collectionBehavior = [.canJoinAllSpaces, // 所有桌面空间都能看到
                              .fullScreenAuxiliary, // 全屏空间里也能看到（全屏小屋要用）
                              .stationary,       // 调度中心 (Mission Control) 时不跟着飞走
                              .ignoresCycle]     // Cmd+` 切窗口时跳过它
        hidesOnDeactivate = false               // NSPanel 默认 App 不在前台就隐藏，必须关掉
        isReleasedWhenClosed = false
        isMovable = false
        animationBehavior = .none
        ignoresMouseEvents = true               // 默认让点击穿透；鼠标移到东西上时再打开
    }

    // 永远不成为"键盘焦点窗口"，所以不会抢走你正在打字的窗口的焦点
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// 系统默认不让窗口顶边超过菜单栏下沿，于是猫拖不到屏幕最上面。
    /// 重写这个方法、原样返回，就是告诉系统"我想放哪就放哪"。
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}




/// 通用的像素画视图：按顺序画一组小图，把鼠标事件转交给 handler。
final class PixelView: NSView {
    weak var handler: PixelMouseHandler?     // weak：避免互相强引用、谁都释放不掉
    var items: [DrawItem] = []
    var pixelScale = CatCanvas.pixelSize     // 一格像素画多大（全屏小屋里建筑会放大）

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    required init?(coder: NSCoder) { fatalError("PixelView 不支持从 storyboard 创建") }

    override var isOpaque: Bool { false }

    /// 窗口不在前台时，第一下点击也要算数
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)
        ctx.interpolationQuality = .none        // 放大时不要模糊，保持像素颗粒感
        let ps = pixelScale
        for item in items {
            ctx.setAlpha(item.alpha)
            ctx.draw(item.image, in: CGRect(x: item.x * ps, y: item.y * ps,
                                            width: CGFloat(item.image.width) * ps * item.scale,
                                            height: CGFloat(item.image.height) * ps * item.scale))
        }
        ctx.setAlpha(1)
    }

    // 用 NSEvent.mouseLocation（全局屏幕坐标），因为拖动时窗口自己也在动
    override func mouseDown(with event: NSEvent) { handler?.pixelMouseDown(self, at: NSEvent.mouseLocation) }
    override func mouseDragged(with event: NSEvent) { handler?.pixelMouseDragged(self, to: NSEvent.mouseLocation) }
    override func mouseUp(with event: NSEvent) { handler?.pixelMouseUp(self, at: NSEvent.mouseLocation) }
    override func rightMouseDown(with event: NSEvent) { handler?.pixelRightMouseDown(self, with: event) }
    override func scrollWheel(with event: NSEvent) { handler?.pixelScroll(self, deltaY: event.scrollingDeltaY) }
}
#endif
