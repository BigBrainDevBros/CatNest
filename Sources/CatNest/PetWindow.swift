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

    /// 根据"鼠标是不是在东西上"决定要不要接收点击（其他地方的点击穿透到下面的窗口）
    func updatePassThrough(hitBox: GridBox?, offsetY: CGFloat = 0, force: Bool = false) {
        let ps = CatCanvas.pixelSize
        let m = NSEvent.mouseLocation
        let gx = Int(floor((m.x - frame.minX) / ps))
        let gy = Int(floor((m.y - frame.minY) / ps - offsetY))
        let over = force || (isVisible && (hitBox?.contains(gx, gy, margin: 1) ?? false))
        if ignoresMouseEvents == over { ignoresMouseEvents = !over }
    }

    /// 同上，但一格一格地判断（猫爬架又高又空，用外框的话会挡住后面一大片窗口）。
    /// hit(x, y) 返回 true = 这一格上有东西
    func updatePassThrough(force: Bool = false, hit: (Int, Int) -> Bool) {
        let ps = CatCanvas.pixelSize
        let m = NSEvent.mouseLocation
        let gx = Int(floor((m.x - frame.minX) / ps))
        let gy = Int(floor((m.y - frame.minY) / ps))
        var over = force
        if !over && isVisible {
            // 鼠标周围 1 格也算，免得边缘点不中
            outer: for dy in -1...1 {
                for dx in -1...1 where hit(gx + dx, gy + dy) {
                    over = true
                    break outer
                }
            }
        }
        if ignoresMouseEvents == over { ignoresMouseEvents = !over }
    }
}

/// 要画的一张小图
struct DrawItem {
    var image: CGImage
    var x: CGFloat          // 左下角位置，单位：像素格
    var y: CGFloat
    var scale: CGFloat = 1  // 1 = 图片的一个像素占一个格子
    var alpha: CGFloat = 1
}

/// 收到鼠标事件的对象要实现这几个方法（protocol = "协议"，相当于一份约定好的方法清单）
@MainActor
protocol PixelMouseHandler: AnyObject {
    func pixelMouseDown(_ view: PixelView, at p: CGPoint)
    func pixelMouseDragged(_ view: PixelView, to p: CGPoint)
    func pixelMouseUp(_ view: PixelView, at p: CGPoint)
    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent)
    func pixelScroll(_ view: PixelView, deltaY: CGFloat)
}

extension PixelMouseHandler {
    /// 默认什么都不做：只有猫关心滚轮（揉肚皮），玩具和柜子不用写这个方法
    func pixelScroll(_ view: PixelView, deltaY: CGFloat) {}
}

/// 通用的像素画视图：按顺序画一组小图，把鼠标事件转交给 handler。
final class PixelView: NSView {
    weak var handler: PixelMouseHandler?     // weak：避免互相强引用、谁都释放不掉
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
        ctx.interpolationQuality = .none        // 放大时不要模糊，保持像素颗粒感
        let ps = CatCanvas.pixelSize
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

/// 根据最近一小段鼠标轨迹估算"甩出去"的速度（猫和玩具共用）
struct DragTracker {
    private var samples: [(t: CFTimeInterval, p: CGPoint)] = []

    mutating func reset(_ p: CGPoint, _ now: CFTimeInterval) { samples = [(now, p)] }

    mutating func add(_ p: CGPoint, _ now: CFTimeInterval) {
        samples.append((now, p))
        samples.removeAll { now - $0.t > 0.12 }
    }

    var velocity: CGVector {
        guard let first = samples.first, let last = samples.last, last.t - first.t > 0.01 else { return .zero }
        let dt = CGFloat(last.t - first.t)
        return CGVector(dx: (last.p.x - first.p.x) / dt, dy: (last.p.y - first.p.y) / dt)
    }

    /// 被甩出去时实际用的速度（打个折，再限制一下上限）
    var throwVelocity: CGVector {
        let v = velocity
        return CGVector(dx: clamp(v.dx * 0.6, -700, 700), dy: clamp(v.dy * 0.5, -300, 700))
    }
}
