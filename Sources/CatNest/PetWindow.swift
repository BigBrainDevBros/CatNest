// Sources/CatNest/PetWindow.swift — Petwindow implementation.

#if canImport(AppKit) && !WINSHIM
import AppKit

/// 一个透明、无边框、置顶、不抢焦点、出现在所有桌面空间的小窗口。
/// 猫、玩具、柜子、置物架都住在这种窗口里。
final class PetPanel: NSPanel {
    /// 窗口层级：数字大的盖住数字小的。普通窗口是 0。
    enum Layer {
        static let toys = NSWindow.Level(rawValue: 3)
        static let cat = NSWindow.Level(rawValue: 4)
        static let top = NSWindow.Level(rawValue: 5)
        static let held = NSWindow.Level(rawValue: 6)
        static let menu = NSWindow.Level(rawValue: 7)
    }

    init(size: NSSize, level: NSWindow.Level) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        self.level = level
        collectionBehavior = [.canJoinAllSpaces,
                              .stationary,
                              .ignoresCycle]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
        animationBehavior = .none
        ignoresMouseEvents = true
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// 系统默认不让窗口顶边超过菜单栏下沿，于是猫拖不到屏幕最上面。
    /// 重写这个方法、原样返回，就是告诉系统"我想放哪就放哪"。
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// 通用的像素画视图：按顺序画一组小图，把鼠标事件转交给 handler。
final class PixelView: NSView {
    weak var handler: PixelMouseHandler?
    var items: [DrawItem] = []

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
        ctx.interpolationQuality = .none
        let ps = CatCanvas.pixelSize
        for item in items {
            ctx.setAlpha(item.alpha)
            ctx.draw(item.image, in: CGRect(x: item.x * ps, y: item.y * ps,
                                            width: CGFloat(item.image.width) * ps * item.scale,
                                            height: CGFloat(item.image.height) * ps * item.scale))
        }
        ctx.setAlpha(1)
    }

    override func mouseDown(with event: NSEvent) { handler?.pixelMouseDown(self, at: NSEvent.mouseLocation) }
    override func mouseDragged(with event: NSEvent) { handler?.pixelMouseDragged(self, to: NSEvent.mouseLocation) }
    override func mouseUp(with event: NSEvent) { handler?.pixelMouseUp(self, at: NSEvent.mouseLocation) }
    override func rightMouseDown(with event: NSEvent) { handler?.pixelRightMouseDown(self, with: event) }
    override func scrollWheel(with event: NSEvent) { handler?.pixelScroll(self, deltaY: event.scrollingDeltaY) }
}
#endif
