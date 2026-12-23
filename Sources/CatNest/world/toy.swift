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

/// 玩具能活动的地面（由 Playroom 每帧算好传进来）
struct Floor {
    var y: CGFloat          // 地面高度
    var minX: CGFloat       // 左边界（柜子右边）
    var maxX: CGFloat       // 右边界（Dock 右端）
}

/// 一个玩具：自己的小窗口 + 简单物理 + 被点击 / 拖动 / 被猫玩时的反应。
@MainActor
final class Toy: PixelMouseHandler {
    let kind: ToyKind
    unowned let room: Playroom          // unowned：玩具一定比 Playroom 先消失，不需要 weak 的可选值
    let ps = CatCanvas.pixelSize

    // MARK: - 状态

    var inCabinet: Bool
    var locked = false                  // 还没用小鱼干解锁：只能待在柜子里，看得见拿不出来
    var slot: Int?                      // 在置物架的第几格（拿出来后也记着，放回去时优先回原位）
    var needsPlacement = false          // 还没决定放在地上哪里
    var pos = CGPoint.zero              // 底边中点，屏幕坐标
    var vel = CGVector.zero
    var onGround = false
    var facingLeft = false
    var heldByUser = false              // 被你用鼠标拎着
    var thrownByUser = false            // 刚被你扔出去、还没落地（飞到柜子上就直接收进去）
    var carriedByCat = false            // 被猫叼在嘴里（由猫的窗口画）
    var occupied = false                // 猫在箱子里（箱子由猫的窗口画）
    weak var claimedBy: CatController?  // 哪只猫正在玩它（别的猫就不来抢了）
    var activeUntil: CFTimeInterval = 0 // 老鼠在跑 / 激光开着 / 泡泡机在吹
    var wiggleUntil: CFTimeInterval = 0
    var particles: [Particle] = []      // 音符、叶子、泡泡（像素格坐标，相对玩具窗口）
    private var rollDistance: CGFloat = 0
    private var nextTurnAt: CFTimeInterval = 0
    private var nextBubbleAt: CFTimeInterval = 0
    private var leavesUntil: CFTimeInterval = 0
    private var nextLeafAt: CFTimeInterval = 0

    // 激光点（单独一个小窗口，在地上乱窜）
    private(set) var dot: CGPoint?
    private var dotTarget: CGFloat = 0
    private var dotRestUntil: CFTimeInterval = 0
    private var dotPanel: PetPanel?

    // MARK: - 窗口

    let panel: PetPanel
    private let view: PixelView
    let halfWidth: CGFloat
    let bodyHeight: CGFloat
    private var box: GridBox?
    private var lastKey: ToyKey?
    private var hadParticles = false

    // MARK: - 鼠标

    private var isPressing = false
    private var pressPoint = CGPoint.zero
    private(set) var drag = DragTracker()
    private var swayVX: CGFloat = 0

    init(kind: ToyKind, room: Playroom, inCabinet: Bool, x: Double?, slot: Int?) {
        self.kind = kind
        self.room = room
        self.inCabinet = inCabinet
        self.slot = slot
        let (w, h) = kind.canvas
        let size = NSSize(width: CGFloat(w) * CatCanvas.pixelSize, height: CGFloat(h) * CatCanvas.pixelSize)
        panel = PetPanel(size: size, level: PetPanel.Layer.toys)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        let idle = room.art.sprite(ToyKey(kind: kind)).box
        halfWidth = CGFloat(idle.width) * CatCanvas.pixelSize / 2
        bodyHeight = CGFloat(idle.maxY - ToyArtist.foot + 1) * CatCanvas.pixelSize
        panel.contentView = view
        view.handler = self
        if let x { pos.x = CGFloat(x) } else { needsPlacement = !inCabinet }
    }

    // MARK: - 给猫和 Playroom 查询用

    var isActive: Bool { CACurrentMediaTime() < activeUntil }
    /// 好好地待在地上
    /// 被单独藏起来了（见 DeskThing.swift）：谁都不会去玩它
    var isTucked: Bool { !inCabinet && room.isTucked(.toy(kind)) }
    var isOnFloor: Bool { !isTucked && !inCabinet && !heldByUser && !carriedByCat }
    /// 猫能不能玩它（逗猫棒被你拎着时也能玩）
    var availableForCat: Bool { !isTucked && !inCabinet && (!heldByUser || kind == .wand) }
    /// 正在动、会把猫吸引过来
    var isLively: Bool {
        if isTucked { return false }
        if heldByUser { return kind == .wand }
        if isActive { return true }
        return (kind == .yarn || kind == .bell) && abs(vel.dx) > 140
    }
    /// 在快速移动（需要 60 帧）
    var isMovingFast: Bool {
        guard !inCabinet, !isTucked else { return false }
        return heldByUser || !onGround || abs(vel.dx) > 0.5 || dot != nil || (kind == .mouse && isActive)
    }

    /// 有慢慢变化的东西（音符、泡泡、晃动），30 帧就够
    var isAnimating: Bool {
        guard !inCabinet, !isTucked else { return false }
        return isActive || !particles.isEmpty || CACurrentMediaTime() < wiggleUntil
    }

    /// 窗口左下角（根据 pos 算，比读窗口位置更及时）
    private var origin: CGPoint {
        CGPoint(x: pos.x - CGFloat(kind.canvas.w) * ps / 2, y: pos.y - CGFloat(ToyArtist.foot) * ps)
    }

    /// 逗猫棒被拎着时羽毛的位置
    var featherTip: CGPoint? {
        guard kind == .wand, heldByUser, let a = room.art.sprite(currentKey(CACurrentMediaTime())).anchor else { return nil }
        return CGPoint(x: origin.x + a.x * ps, y: origin.y + a.y * ps)
    }

    /// 被拎着时，鼠标抓的是哪里（距离底边多高）
    var gripHeight: CGFloat {
        if kind == .wand && heldByUser { return CGFloat(kind.canvas.h - 2 - ToyArtist.foot) * ps }
        return bodyHeight / 2
    }

    // MARK: - 动作

    func push(vx: CGFloat, vy: CGFloat) {
        vel.dx += vx
        if vy > 0 { vel.dy = vy; onGround = false }
        wiggleUntil = CACurrentMediaTime() + 0.4
    }

    func wiggle(_ now: CFTimeInterval) { wiggleUntil = now + 0.6 }

    /// 打开（老鼠上发条、激光笔开灯、泡泡机开始吹）
    func activate(_ now: CFTimeInterval) {
        switch kind {
        case .mouse:
            activeUntil = now + 6
            nextTurnAt = now + .random(in: 0.8...1.6)
            facingLeft = Bool.random()
            onGround = true
        case .laser:
            activeUntil = now + 8
        case .bubbles:
            activeUntil = now + 6
            nextBubbleAt = now
        default:
            break
        }
    }

    func deactivate() {
        activeUntil = 0
        if kind == .mouse { vel.dx = 0 }
    }

    /// 被你单击
    func clicked(_ now: CFTimeInterval) {
        switch kind {
        case .mouse, .bubbles: activate(now)
        case .laser: isActive ? deactivate() : activate(now)
        case .bell: push(vx: 0, vy: 220); addNotes(2)
        case .yarn, .fish, .catnip: push(vx: 0, vy: 160)
        default: wiggle(now)
        }
    }

    func addNotes(_ n: Int) {
        let top = bodyHeight / ps + 1
        for i in 0..<n {
            particles.append(Particle(kind: .note, x: CGFloat(kind.canvas.w) / 2 - 2 + .random(in: -3...3), y: top,
                                      vx: .random(in: -2...2), vy: .random(in: 5...8), age: -CGFloat(i) * 0.15, life: 1.2))
        }
    }

    func emitLeaves(until t: CFTimeInterval) { leavesUntil = t }

    func pickUpByCat() {
        carriedByCat = true
        vel = .zero
    }

    func dropByCat(at p: CGPoint) {
        carriedByCat = false
        pos = p
        vel = .zero
        onGround = false
    }

    func leaveBox(at p: CGPoint) {
        occupied = false
        pos = p
        vel = .zero
    }

    /// 从柜子里拖出来时，鼠标事件由置物架转过来
    func beginHeld(at p: CGPoint) { drag.reset(p, CACurrentMediaTime()) }

    func moveHeld(to p: CGPoint) {
        let now = CACurrentMediaTime()
        drag.add(p, now)
        swayVX = drag.velocity.dx
        pos = CGPoint(x: p.x, y: p.y - gripHeight)
        room.toyDragged(self, to: p)
        render(now: now, hidden: room.hidden)
    }

    // MARK: - 泡泡

    private static let bubbleSizes: [Particle.Kind: CGFloat] = [.bubble: 5, .bigBubble: 7]

    /// 还飘着的泡泡（屏幕坐标的中心点）
    func bubbleCenters() -> [CGPoint] {
        particles.compactMap { p in
            guard p.age >= 0, let size = Self.bubbleSizes[p.kind] else { return nil }
            return CGPoint(x: origin.x + (p.x + size / 2) * ps, y: origin.y + (p.y + size / 2) * ps)
        }
    }

    /// 猫够得着、离猫最近的泡泡
    func bestBubble(near x: CGFloat, ground: CGFloat, maxHeight: CGFloat) -> CGPoint? {
        bubbleCenters().filter { $0.y - ground > 14 && $0.y - ground < maxHeight }
            .min { abs($0.x - x) < abs($1.x - x) }
    }

    /// 猫碰到泡泡：啪！
    func popBubble(near p: CGPoint, radius: CGFloat) -> Bool {
        for i in particles.indices {
            guard particles[i].age >= 0, let size = Self.bubbleSizes[particles[i].kind] else { continue }
            let c = CGPoint(x: origin.x + (particles[i].x + size / 2) * ps, y: origin.y + (particles[i].y + size / 2) * ps)
            if hypot(c.x - p.x, c.y - p.y) < radius + size * ps / 2 {
                particles[i].kind = .pop
                particles[i].age = 0
                particles[i].life = 0.3
                particles[i].vx = 0
                particles[i].vy = 0
                return true
            }
        }
        return false
    }

    // MARK: - 每帧更新

    func step(now: CFTimeInterval, dt: CGFloat, ground: Floor) {
        stepParticles(dt: dt)
        if kind == .laser {
            if isActive && !inCabinet { stepDot(now: now, dt: dt, ground: ground) } else { dot = nil }
        }
        guard !inCabinet, !heldByUser, !carriedByCat, !occupied else { return }

        let lo = ground.minX + halfWidth, hi = ground.maxX - halfWidth
        if isActive {
            switch kind {
            case .mouse where onGround:
                if now >= nextTurnAt {
                    facingLeft.toggle()
                    nextTurnAt = now + .random(in: 0.7...1.8)
                }
                if pos.x <= lo + 2 { facingLeft = false }
                if pos.x >= hi - 2 { facingLeft = true }
                vel.dx = (facingLeft ? -1 : 1) * 140
            case .bubbles:
                if now >= nextBubbleAt {
                    spawnBubble()
                    nextBubbleAt = now + .random(in: 0.3...0.55)
                }
            default:
                break
            }
        }
        if kind == .catnip && now < leavesUntil && now >= nextLeafAt {
            spawnLeaf()
            nextLeafAt = now + 0.35
        }

        // 地面变了：变低就掉下去，变高就被托上来
        if onGround && pos.y > ground.y + 1 { onGround = false }
        if pos.y < ground.y - 1 {
            pos.y = ground.y
            vel.dy = max(vel.dy, 0)
            onGround = true
        }

        if !onGround {
            vel.dy = max(vel.dy - Physics.gravity * dt, -Physics.maxFallSpeed)
            // 在地面范围外面往下掉：空中往里修正，保证落在地上（和猫一样）
            if (pos.x < lo || pos.x > hi) && pos.y > ground.y && vel.dy < 0 {
                let above = pos.y - ground.y
                let fall = (vel.dy + sqrt(vel.dy * vel.dy + 2 * Physics.gravity * above)) / Physics.gravity
                vel.dx = clamp((clamp(pos.x, lo, hi) - pos.x) / max(fall, 1.0 / 60), -800, 800)
            }
        }
        pos.x += vel.dx * dt
        pos.y += vel.dy * dt

        if pos.y <= ground.y && vel.dy <= 0 {
            pos.y = ground.y
            if !onGround && vel.dy < -90 && kind.bounciness > 0 {
                vel.dy = -vel.dy * kind.bounciness          // 弹起来
                if kind == .bell { addNotes(1) }
            } else {
                vel.dy = 0
                onGround = true
            }
        }
        if onGround {
            // 左右撞墙弹回来
            if pos.x < lo { pos.x = lo; vel.dx = abs(vel.dx) * 0.5 }
            if pos.x > hi { pos.x = hi; vel.dx = -abs(vel.dx) * 0.5 }
            // 摩擦力让它慢慢停下（跑起来的老鼠除外）
            if !(kind == .mouse && isActive) {
                let f = kind.friction * dt
                vel.dx = abs(vel.dx) <= f ? 0 : vel.dx - (vel.dx > 0 ? f : -f)
            }
            rollDistance += abs(vel.dx * dt)
            if kind == .bell && abs(vel.dx) > 50 && CGFloat.random(in: 0..<1) < dt * 2.5 { addNotes(1) }
        }
    }

    private func stepParticles(dt: CGFloat) {
        guard !particles.isEmpty else { return }
        for i in particles.indices {
            particles[i].age += dt
            guard particles[i].age > 0 else { continue }
            if Self.bubbleSizes[particles[i].kind] != nil {     // 泡泡飘的时候左右晃
                particles[i].vx = clamp(particles[i].vx + .random(in: -4...4) * dt, -2.5, 2.5)
            }
            particles[i].x += particles[i].vx * dt
            particles[i].y += particles[i].vy * dt
        }
        particles.removeAll { $0.age >= $0.life }
    }

    private func spawnBubble() {
        let big = Double.random(in: 0..<1) < 0.3
        let size: CGFloat = big ? 7 : 5
        particles.append(Particle(kind: big ? .bigBubble : .bubble,
                                  x: CGFloat(kind.canvas.w) / 2 - size / 2, y: CGFloat(ToyArtist.foot) + 7,
                                  vx: .random(in: -1.5...1.5), vy: .random(in: 6...10), age: 0, life: .random(in: 3...4.5)))
    }

    private func spawnLeaf() {
        particles.append(Particle(kind: Bool.random() ? .leaf : .sparkle,
                                  x: CGFloat(kind.canvas.w) / 2 - 1 + .random(in: -4...3), y: bodyHeight / ps,
                                  vx: .random(in: -3...3), vy: .random(in: 4...7), age: 0, life: 1.4))
    }

    /// 激光点：在地上快速乱窜，停一下，再窜
    private func stepDot(now: CFTimeInterval, dt: CGFloat, ground: Floor) {
        let lo = ground.minX + 10, hi = ground.maxX - 10
        var d = dot ?? CGPoint(x: clamp(pos.x + (Bool.random() ? -60 : 60), lo, hi), y: ground.y)
        if dot == nil { dotTarget = d.x }
        d.y = ground.y
        if now >= dotRestUntil {
            let dx = dotTarget - d.x
            let speed: CGFloat = 340
            if abs(dx) <= speed * dt {
                d.x = dotTarget
                dotRestUntil = now + .random(in: 0.25...0.9)
                let jump = CGFloat.random(in: 80...320) * (Bool.random() ? 1 : -1)
                var next = d.x + jump
                if next < lo || next > hi { next = d.x - jump }
                dotTarget = clamp(next, lo, hi)
            } else {
                d.x += dx > 0 ? speed * dt : -speed * dt
            }
        }
        dot = d
    }

    // MARK: - 画出来

    func currentKey(_ now: CFTimeInterval) -> ToyKey {
        var key = ToyKey(kind: kind, facingLeft: facingLeft && kind == .mouse)
        let wiggling = now < wiggleUntil
        switch kind {
        case .yarn: key.frame = Int(rollDistance / 5) % 3
        case .bell: key.frame = Int(rollDistance / 6) % 2
        case .mouse: key.frame = isActive ? Int(now * 12) % 2 : 0
        case .wand:
            if heldByUser {
                key.variant = .held
                key.frame = swayVX > 60 ? 0 : (swayVX < -60 ? 2 : 1)     // 手往右甩，羽毛落在左边
            } else {
                key.frame = wiggling ? Int(now * 10) % 2 : 0
            }
        case .laser: key.variant = isActive ? .on : .normal
        case .bubbles:
            key.variant = isActive ? .on : .normal
            key.frame = Int(now * 4) % 2
        case .scratcher, .fish: key.frame = wiggling ? Int(now * 10) % 2 : 0
        default: break
        }
        return key
    }

    func render(now: CFTimeInterval, hidden: Bool) {
        renderDot(hidden: hidden)
        guard !hidden, !inCabinet, !carriedByCat, !occupied else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let key = currentKey(now)
        let sprite = room.art.sprite(key)
        box = sprite.box
        let o = NSPoint(x: origin.x.rounded(), y: origin.y.rounded())
        if panel.frame.origin != o { panel.setFrameOrigin(o) }
        if !panel.isVisible { panel.orderFrontRegardless() }
        if key != lastKey || !particles.isEmpty || hadParticles {
            var items = [DrawItem(image: sprite.image, x: 0, y: 0)]
            for p in particles where p.age >= 0 {
                items.append(DrawItem(image: room.art.particle(p.kind), x: floor(p.x), y: floor(p.y),
                                      alpha: max(0, 1 - pow(p.age / p.life, 3))))
            }
            view.items = items
            view.needsDisplay = true
        }
        lastKey = key
        hadParticles = !particles.isEmpty
        panel.updatePassThrough(hitBox: box, force: isPressing || heldByUser)
    }

    private func renderDot(hidden: Bool) {
        guard let d = dot, !hidden else {
            if dotPanel?.isVisible == true { dotPanel?.orderOut(nil) }
            return
        }
        if dotPanel == nil {
            let size = NSSize(width: 5 * ps, height: 5 * ps)
            let p = PetPanel(size: size, level: PetPanel.Layer.toys)
            let v = PixelView(frame: NSRect(origin: .zero, size: size))
            v.items = [DrawItem(image: room.art.particle(.laserDot), x: 0, y: 0)]
            p.contentView = v
            dotPanel = p
        }
        guard let p = dotPanel else { return }
        p.setFrameOrigin(NSPoint(x: (d.x - 2.5 * ps).rounded(), y: d.y.rounded()))
        if !p.isVisible { p.orderFrontRegardless() }
    }

    // MARK: - 鼠标

    func pixelMouseDown(_ view: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
        drag.reset(p, CACurrentMediaTime())
    }

    func pixelMouseDragged(_ view: PixelView, to p: CGPoint) {
        guard isPressing else { return }
        if !heldByUser {
            guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) > 4 else { return }
            room.beginUserDrag(self)
        }
        moveHeld(to: p)
    }

    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        if heldByUser {
            room.endUserDrag(self, at: p)
        } else {
            room.toyClicked(self)
        }
    }

    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        room.onThingRightClick?(.toy(kind), panel.frame)
    }
}
