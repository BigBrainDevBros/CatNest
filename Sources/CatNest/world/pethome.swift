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

/// 小家：猫的小房子、蛇的玻璃饲养箱、小鸟的吊笼、仓鼠的笼子、狗垫、老虎窝，还有大家一起玩的游乐屋。
///
/// - 家里有猫就有小房子，有蛇就有饲养箱……不用买，也拆不掉；只有游乐屋要在商店里买
/// - 商店里可以升到 3 级：更漂亮，睡得更舒服，占的地方不变
/// - 第一次出现时找一块空地方放；按住可以左右拖着换位置（会存档）
/// - 猫困了会走进小房子，睡在门里的软垫上；蛇困了会爬进饲养箱，盘在沙子上睡
///   （宠物自己的窗口在小家前面，看起来就是睡在里面）
/// - 鸟笼和树枝从屏幕顶上挂下来，不占地面，只能左右挪
/// - 点一下晃一晃，右键打开商店
///
/// 样子在 PetHomeArt.swift。
@MainActor
final class PetHome: PixelMouseHandler {
    unowned let room: Playroom
    let kind: PetHomeKind
    var state: PetHomeState
    /// 一格像素多大（全屏小屋里会放大，见 RoomLayout.swift）
    var ps: CGFloat { room.buildingPixel }

    init(room: Playroom, kind: PetHomeKind, state: PetHomeState) {
        self.room = room
        self.kind = kind
        self.state = state
        let cells = PetHomeArt.size(kind), p = CatCanvas.pixelSize
        let size = NSSize(width: CGFloat(cells.w) * p, height: CGFloat(cells.h) * p)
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
    private(set) var ground = Floor(y: 0, minX: 0, maxX: 0)
    private var wobbleUntil: CFTimeInterval = 0
    /// 仓鼠跑轮转到第几帧（仓鼠在上面跑的时候由它来改）
    var spin = 0 {
        didSet { if spin != oldValue { image = nil; shownWobble = .min } }
    }
    private var image: CGImage?
    private var shownStyle = ""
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
    var isDragged: Bool { dragging }
    /// 几级（1 到 3）
    var level: Int { PetHomeRules.clampLevel(state.level ?? 1) }

    /// 升一级：换个更漂亮的样子，晃一晃
    func upgrade() {
        state.level = PetHomeRules.clampLevel(level + 1)
        celebrate()
    }

    func celebrate() {
        wobbleUntil = CACurrentMediaTime() + 0.6
        room.requestFrame()
    }

    /// 小家里的一个位置（从正中间往右几格、离地几格）在屏幕上的哪里
    func point(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: pos.x + CGFloat(x) * ps, y: pos.y + CGFloat(y) * ps)
    }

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
        CGPoint(x: pos.x - CGFloat(PetHomeArt.center(kind)) * ps, y: pos.y - CGFloat(PetHomeArt.foot) * ps)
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
        if let h = room.openDogHouse { blocks.append((Double(h.frame.minX), Double(h.frame.maxX))) }
        if let a = room.aquarium { blocks.append((Double(a.pos.x - a.halfWidth), Double(a.pos.x + a.halfWidth))) }
        if kind.hangs { blocks = [] }               // 挂在上面的只躲开别的挂着的
        for other in room.homes where other !== self && other.placed && other.kind.hangs == kind.hangs {
            blocks.append((Double(other.frame.minX), Double(other.frame.maxX)))
        }
        // 小房子偏左，饲养箱偏右，鸟笼最左，仓鼠笼最右
        let share: CGFloat
        switch kind {
        case .catHouse: share = 0.3
        case .terrarium: share = 0.7
        case .birdPerch: share = 0.12
        case .hamsterCage: share = 0.88
        case .dogBed: share = 0.8
        case .tigerDen: share = 0.6
        case .playhouse: share = 0.45
        case .branch1: share = 0.32
        case .branch2: share = 0.55
        case .branch3: share = 0.75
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
        // 挂着的：g 是天花板，从上往下量
        let restY = kind.hangs ? g.y - frame.height : g.y
        if !placed {
            pos = CGPoint(x: want, y: restY)
            placed = true
        }
        var dx: CGFloat = 0
        if !dragging {
            dx = want - pos.x
            let slide = 300 * dt
            pos.x = abs(dx) <= slide ? want : pos.x + (dx > 0 ? slide : -slide)
        }
        if !kind.hangs, pos.y > g.y + 0.5 {                      // 地面变低（进了全屏）：掉下去
            velY -= Physics.gravity * dt
            pos.y = max(g.y, pos.y + velY * dt)
            if pos.y == g.y { velY = 0 }
        } else {
            pos.y = restY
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
        panel.fit(view, cells: PetHomeArt.size(kind), pixel: ps)
        if panel.frame.origin != frameOrigin { panel.setFrameOrigin(frameOrigin) }
        if !panel.isVisible { panel.orderFrontRegardless() }
        let furnished = room.isEnlarged             // 全屏小屋里放大了：里面也布置起来
        let style = "\(level)|\(furnished)"
        if image == nil || style != shownStyle {
            shownStyle = style
            shownWobble = .min
            let g = PetHomeArt.draw(kind, spin: spin, level: level, furnished: furnished)
            mask = g
            image = g.makeImage(palette: room.art.palette)
        }
        let wob: Int = now < wobbleUntil ? (Int(now * 16) % 2 == 0 ? 1 : -1) : 0
        if wob != shownWobble, let img = image {
            shownWobble = wob
            view.items = [DrawItem(image: img, x: CGFloat(wob), y: 0)]
            view.needsDisplay = true
        }
        panel.updatePassThrough(force: isPressing, pixel: ps) { [weak self] x, y in self?.isSolid(x, y) ?? false }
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

    func pixelRightMouseDown(_ v: PixelView, with event: NSEvent) { room.onThingRightClick?(.home(kind), frame) }
}

extension Playroom {
    /// 某种小家（没有、或者被单独藏起来了就是 nil）
    func home(_ kind: PetHomeKind) -> PetHome? { isTucked(.home(kind)) ? nil : anyHome(kind) }

    /// 藏起来的也算
    func anyHome(_ kind: PetHomeKind) -> PetHome? { homes.first { $0.kind == kind } }

    /// 每帧看一眼：家里有这种宠物就摆出小家，没有了就收起来
    func syncHomes() {
        let catCount = cats.filter { !$0.isStray }.count
        for kind in PetHomeKind.allCases {
            let want = PetHomeRules.wanted(kind, cats: catCount, snakes: snakes.count,
                                           birds: critters.filter { $0.kind == .bird }.count,
                                           hamsters: critters.filter { $0.kind == .hamster }.count,
                                           dogs: dogs.filter { !$0.isVisitor }.count, dogHouseFits: dogHouse?.capacity ?? 0,
                                           tigers: tigers.count, playhouseLevel: homeStates[.playhouse]?.level ?? 0,
                                           bought: (homeStates[kind]?.level ?? 0) > 0)
            if want, anyHome(kind) == nil {
                let h = PetHome(room: self, kind: kind, state: homeStates[kind] ?? PetHomeState())
                h.onMoved = { [weak self, weak h] in
                    guard let self, let h else { return }
                    self.homeStates[h.kind] = h.state
                    self.onHomeMoved?()
                }
                homes.append(h)
            } else if !want, let h = anyHome(kind) {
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
