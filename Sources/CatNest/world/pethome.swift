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

/// 送的小家：猫的小房子、蛇的玻璃饲养箱、小鸟的站架、仓鼠的笼子。
///
/// - 家里有猫就有小房子，有蛇就有饲养箱，不用买，也拆不掉
/// - 第一次出现时找一块空地方放；按住可以左右拖着换位置（会存档）
/// - 猫困了会走进小房子，睡在门里的软垫上；蛇困了会爬进饲养箱，盘在沙子上睡
///   （宠物自己的窗口在小家前面，看起来就是睡在里面）
/// - 点一下晃一晃
///
/// 样子在 PetHomeArt.swift。
@MainActor
final class PetHome: PixelMouseHandler {
    unowned let room: Playroom
    let kind: PetHomeKind
    var state: PetHomeState
    let ps = CatCanvas.pixelSize

    init(room: Playroom, kind: PetHomeKind, state: PetHomeState) {
        self.room = room
        self.kind = kind
        self.state = state
        let size = NSSize(width: CGFloat(PetHomeArt.canvas.w) * ps, height: CGFloat(PetHomeArt.canvas.h) * ps)
        panel = PetPanel(size: size, level: PetPanel.Layer.toys)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
    }

    /// 已经放到地上了
    private(set) var placed = false
    var pos = CGPoint.zero                  // 底边中点（屏幕坐标）
    /// 被拖到了新位置（Playroom 转给 AppDelegate 存档）
    var onMoved: (@MainActor () -> Void)?

    private let panel: PetPanel
    private let view: PixelView
    private var velY: CGFloat = 0
    private var sliding = false
    private var ground = Floor(y: 0, minX: 0, maxX: 0)
    private var wobbleUntil: CFTimeInterval = 0
    /// 仓鼠跑轮转到第几帧（仓鼠在上面跑的时候由它来改）
    var spin = 0 {
        didSet { if spin != oldValue { image = nil; shownWobble = .min } }
    }
    private var image: CGImage?
    private var mask: PixelGrid?
    private var shownWobble = Int.min
    private var isPressing = false
    private var pressPoint = CGPoint.zero
    private var dragging = false
    private var grabDX: CGFloat = 0

    /// 一半宽，pt
    var halfWidth: CGFloat { CGFloat(PetHomeArt.half(kind)) * ps }
    /// 宠物睡觉的地方（门里的软垫 / 沙子正中间）
    var bedX: CGFloat { pos.x }
    /// 滑到位以后软垫在哪（刚整理完时小家还在路上）
    var settledBedX: CGFloat { placed ? wantX(ground) : pos.x }
    var isMoving: Bool { dragging || sliding }

    var wantsFPS: Double {
        if isMoving { return 60 }
        return CACurrentMediaTime() < wobbleUntil ? 30 : 0
    }

    /// 在屏幕上占的范围
    var frame: CGRect {
        let top = CGFloat(PetHomeArt.topRow(kind) - PetHomeArt.foot + 1) * ps
        return CGRect(x: pos.x - halfWidth, y: pos.y, width: halfWidth * 2, height: top)
    }

    private var origin: CGPoint {
        CGPoint(x: pos.x - CGFloat(PetHomeArt.cx) * ps, y: pos.y - CGFloat(PetHomeArt.foot) * ps)
    }

    // MARK: - 位置（和鱼缸一样：相对地面正中间）

    private func range(_ g: Floor) -> (lo: CGFloat, hi: CGFloat) {
        let lo = g.minX + halfWidth
        return (lo, max(lo, g.maxX - halfWidth))
    }

    private func middle(_ g: Floor) -> CGFloat { (g.minX + g.maxX) / 2 }

    /// 一键整理：把中心摆到 x
    func place(centerX x: CGFloat, ground g: Floor) {
        state.offsetX = Double(x - middle(g))
    }

    /// 第一次出现：找一块不挡着爬架、狗窝、鱼缸和别的小家的地方，记下来
    private func pickFirstSpot(_ g: Floor) {
        let r = range(g)
        var blocks: [(Double, Double)] = []
        if room.tree.exists { blocks.append((Double(room.tree.leftEdge), Double(room.tree.rightEdge))) }
        if let h = room.dogHouse { blocks.append((Double(h.frame.minX), Double(h.frame.maxX))) }
        if let a = room.aquarium { blocks.append((Double(a.pos.x - a.halfWidth), Double(a.pos.x + a.halfWidth))) }
        for other in room.homes where other !== self && other.placed {
            blocks.append((Double(other.frame.minX), Double(other.frame.maxX)))
        }
        // 小房子偏左，饲养箱偏右，站架最左，仓鼠笼最右
        let share: CGFloat
        switch kind {
        case .catHouse: share = 0.3
        case .terrarium: share = 0.7
        case .birdPerch: share = 0.12
        case .hamsterCage: share = 0.88
        }
        let preferred = g.minX + (g.maxX - g.minX) * share
        let x = AquariumRules.freeSpot(preferred: Double(preferred), half: Double(halfWidth + 3 * ps),
                                       lo: Double(r.lo), hi: Double(r.hi), blocks: blocks)
        state.offsetX = x - Double(middle(g))
        onMoved?()
    }

    private func wantX(_ g: Floor) -> CGFloat {
        let r = range(g)
        return clamp(middle(g) + CGFloat(state.offsetX ?? 0), r.lo, r.hi)
    }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat, ground g: Floor) {
        ground = g
        guard g.maxX > g.minX else { return }
        if state.offsetX == nil { pickFirstSpot(g) }
        let want = wantX(g)
        if !placed {
            pos = CGPoint(x: want, y: g.y)
            placed = true
        }
        var dx: CGFloat = 0
        if !dragging {
            dx = want - pos.x
            let slide = 300 * dt
            pos.x = abs(dx) <= slide ? want : pos.x + (dx > 0 ? slide : -slide)
        }
        if pos.y > g.y + 0.5 {                      // 地面变低（进了全屏）：掉下去
            velY -= Physics.gravity * dt
            pos.y = max(g.y, pos.y + velY * dt)
            if pos.y == g.y { velY = 0 }
        } else {
            pos.y = g.y
            velY = 0
        }
        sliding = abs(dx) > 0.5 || velY != 0
    }

    // MARK: - 画

    func invalidateArt() {
        image = nil
        shownWobble = .min
    }

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden, placed else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let o = origin
        let frameOrigin = NSPoint(x: o.x.rounded(), y: o.y.rounded())
        if panel.frame.origin != frameOrigin { panel.setFrameOrigin(frameOrigin) }
        if !panel.isVisible { panel.orderFrontRegardless() }
        if image == nil {
            let g = PetHomeArt.draw(kind, spin: spin)
            mask = g
            image = g.makeImage(palette: room.art.palette)
        }
        let wob: Int = now < wobbleUntil ? (Int(now * 16) % 2 == 0 ? 1 : -1) : 0
        if wob != shownWobble, let img = image {
            shownWobble = wob
            view.items = [DrawItem(image: img, x: CGFloat(wob), y: 0)]
            view.needsDisplay = true
        }
        panel.updatePassThrough(force: isPressing) { [weak self] x, y in self?.isSolid(x, y) ?? false }
    }

    private func isSolid(_ x: Int, _ y: Int) -> Bool {
        guard let m = mask else { return false }
        return m[x, y] != .clear
    }

    /// 要不要关掉窗口（宠物都没了，小家收起来）
    func close() {
        panel.orderOut(nil)
    }

    // MARK: - 鼠标

    func pixelMouseDown(_ v: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
        grabDX = p.x - pos.x
        dragging = false
    }

    func pixelMouseDragged(_ v: PixelView, to p: CGPoint) {
        guard isPressing else { return }
        if !dragging {
            guard abs(p.x - pressPoint.x) > 6 else { return }
            dragging = true
        }
        let r = range(ground)
        pos.x = clamp(p.x - grabDX, r.lo, r.hi)
        state.offsetX = Double(pos.x - middle(ground))
        room.requestFrame()
    }

    func pixelMouseUp(_ v: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        if dragging {
            dragging = false
            onMoved?()
            room.requestFrame()
            return
        }
        guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 6 else { return }
        wobbleUntil = CACurrentMediaTime() + 0.35
        room.requestFrame()
    }

    func pixelRightMouseDown(_ v: PixelView, with event: NSEvent) {}
}

extension Playroom {
    /// 某种小家（没有就是 nil）
    func home(_ kind: PetHomeKind) -> PetHome? { homes.first { $0.kind == kind } }

    /// 每帧看一眼：家里有这种宠物就摆出小家，没有了就收起来
    func syncHomes() {
        let catCount = cats.filter { !$0.isStray }.count
        for kind in PetHomeKind.allCases {
            let want = PetHomeRules.wanted(kind, cats: catCount, snakes: snakes.count,
                                           birds: critters.filter { $0.kind == .bird }.count,
                                           hamsters: critters.filter { $0.kind == .hamster }.count)
            if want, home(kind) == nil {
                let h = PetHome(room: self, kind: kind, state: homeStates[kind] ?? PetHomeState())
                h.onMoved = { [weak self, weak h] in
                    guard let self, let h else { return }
                    self.homeStates[h.kind] = h.state
                    self.onHomeMoved?()
                }
                homes.append(h)
            } else if !want, let h = home(kind) {
                homeStates[kind] = h.state
                h.close()
                homes.removeAll { $0 === h }
            }
        }
    }

    /// 存档用：每个小家现在的位置
    func currentHomeStates() -> [PetHomeKind: PetHomeState] {
        var out = homeStates
        for h in homes { out[h.kind] = h.state }
        return out
    }
}
