import AppKit
import QuartzCore

/// 喂食碗和自动饮水机。放在地面最右边，单击就加满。
/// 猫饿了 / 渴了会自己走过来用，每次用掉一份。
@MainActor
final class Station: PixelMouseHandler {
    enum Kind { case food, water }

    let kind: Kind
    unowned let room: Playroom
    let ps = CatCanvas.pixelSize

    /// 还剩多少（0...1）
    var level: Double
    /// 猫每次用掉多少：一碗粮够吃 4 顿，一箱水够喝 6 次
    var portion: Double { kind == .food ? 0.25 : 1.0 / 6 }
    var isEmpty: Bool { level < portion - 0.001 }
    /// 正在用（或正走过来要用）的猫
    weak var user: CatController?

    var pos = CGPoint.zero              // 底边中点
    private var velY: CGFloat = 0
    private var placed = false
    private(set) var isMoving = false
    private var wiggleUntil: CFTimeInterval = 0

    private let panel: PetPanel
    private let view: PixelView
    private var box: GridBox?
    private var shownStep = -1
    private var isPressing = false
    private var pressPoint = CGPoint.zero

    init(kind: Kind, room: Playroom, level: Double) {
        self.kind = kind
        self.room = room
        self.level = min(max(level, 0), 1)
        let (w, h) = Self.canvas(kind)
        let size = NSSize(width: CGFloat(w) * CatCanvas.pixelSize, height: CGFloat(h) * CatCanvas.pixelSize)
        panel = PetPanel(size: size, level: PetPanel.Layer.toys)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
    }

    var name: String { kind == .food ? "喂食碗" : "饮水机" }
    var halfWidth: CGFloat { (kind == .food ? 6 : 5.5) * ps }
    var frame: CGRect { panel.frame }
    var isAnimating: Bool { isMoving || CACurrentMediaTime() < wiggleUntil }

    /// 这只猫现在能不能来用（别的猫正在用、或者正走过来，就不能）
    func isFree(for cat: CatController) -> Bool {
        guard let u = user, u !== cat else { return true }
        return !(u.pendingStation === self || u.usingStation === self)
    }

    func consume() {
        level = max(0, level - portion)
    }

    func refill() {
        level = 1
        wiggleUntil = CACurrentMediaTime() + 0.35
    }

    /// 贴着地面；地面变了（全屏、Dock 变宽变窄）就跟着挪
    func step(now: CFTimeInterval, dt: CGFloat, x: CGFloat, groundY: CGFloat) {
        if !placed {
            pos = CGPoint(x: x, y: groundY)
            placed = true
        }
        let dx = x - pos.x
        let slide = 300 * dt
        pos.x = abs(dx) <= slide ? x : pos.x + (dx > 0 ? slide : -slide)
        if pos.y > groundY + 0.5 {
            velY -= Physics.gravity * dt
            pos.y = max(groundY, pos.y + velY * dt)
            if pos.y == groundY { velY = 0 }
        } else {
            pos.y = groundY
            velY = 0
        }
        isMoving = abs(dx) > 0.5 || velY != 0
    }

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let (w, _) = Self.canvas(kind)
        let wiggle: CGFloat = now < wiggleUntil ? (Int(now * 16) % 2 == 0 ? 1 : -1) : 0
        let origin = NSPoint(x: (pos.x - CGFloat(w) * ps / 2 + wiggle).rounded(), y: (pos.y - CGFloat(ToyArtist.foot) * ps).rounded())
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
        if !panel.isVisible { panel.orderFrontRegardless() }

        // 剩余量分成几档来画，档位变了才重画
        let steps = kind == .food ? 3 : 11
        let step = level <= 0.01 ? 0 : max(1, Int((level * Double(steps)).rounded()))
        if step != shownStep {
            shownStep = step
            let grid = Self.draw(kind, step: step)
            box = grid.boundingBox
            view.items = [DrawItem(image: grid.makeImage(palette: room.art.palette), x: 0, y: 0)]
            view.needsDisplay = true
        }
        panel.updatePassThrough(hitBox: box, force: isPressing)
    }

    // MARK: - 画

    static func canvas(_ kind: Kind) -> (w: Int, h: Int) { kind == .food ? (16, 10) : (15, 22) }

    /// step = 剩余量的档位（0 = 空）
    static func draw(_ kind: Kind, step: Int) -> PixelGrid {
        let (w, h) = canvas(kind)
        var g = PixelGrid(width: w, height: h)
        let cx = w / 2, foot = ToyArtist.foot
        var p = Part()
        switch kind {
        case .food:                                 // 蓝色的碗，猫粮堆得越高表示越多
            p.rect(cx - 4, foot, cx + 3, foot, .bowlDark)
            p.rect(cx - 5, foot + 1, cx + 4, foot + 1, .bowl)
            p.rect(cx - 5, foot + 2, cx + 4, foot + 2, .bowlRim)
            let rows = [(cx - 4, cx + 3), (cx - 3, cx + 2), (cx - 1, cx)]
            for i in 0..<min(step, 3) {
                for x in rows[i].0...rows[i].1 { p.add(x, foot + 3 + i, (x + i) % 2 == 0 ? .food : .foodLight) }
            }
        case .water:                                // 下面是接水的小盆，上面是透明水箱，水位看得见
            p.rect(cx - 6, foot, cx + 5, foot, .plasticDark)
            p.rect(cx - 6, foot + 1, cx + 5, foot + 2, .plastic)
            p.rect(cx - 5, foot + 3, cx + 4, foot + 3, step > 0 ? .bubble : .plasticDark)
            p.roundRect(cx - 3, foot + 4, cx + 2, foot + 15, radius: 0) { _, y in
                y - (foot + 4) < step ? .bubble : .bubbleShine
            }
            p.rect(cx - 2, foot + 16, cx + 1, foot + 17, .plasticDark)
        }
        g.stamp(p, outline: .full)
        return g
    }

    // MARK: - 鼠标

    func pixelMouseDown(_ view: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
    }

    func pixelMouseDragged(_ view: PixelView, to p: CGPoint) {}

    /// 单击：加满
    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        if hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 6 { room.refill(self) }
    }

    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        room.onRightClick?(panel.frame)
    }
}
