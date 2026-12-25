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

/// 学习模式的木牌时钟：从屏幕右上角用绳子挂下来。
///
/// - 打开学习模式：木牌从上面掉下来，弹两下，晃一晃
/// - 按住木牌左右拖：它绕着钉子摆；松手会自己荡来荡去，慢慢停下（像秋千）
/// - 还没开始时：用力摇一摇（或者点一下）就开始 25 分钟学习
/// - 学习中点一下：轻轻推它一下；右键：暂停 / 继续
/// - 关掉学习模式：木牌被拉回上面
///
/// 木牌摆的时候不歪，一直竖着，只沿着圆弧荡（像素保持方正）。
/// 摆动是"单摆"：角加速度 = -k * sin(角度) - 阻尼 * 角速度。画在 StudyClockArt.swift。
@MainActor
final class StudyClock: PixelMouseHandler {
    unowned let room: Playroom
    let ps = CatCanvas.pixelSize

    /// 现在要显示什么（AppDelegate 给）
    var faceProvider: (@MainActor () -> StudyFace)?
    /// 等着开始的时候被摇动 / 点了一下
    var onShaken: (@MainActor () -> Void)?
    /// 右键：暂停 / 继续
    var onRightClick: (@MainActor () -> Void)?
    /// 收回上面去了（可以扔掉了）
    var onGone: (@MainActor () -> Void)?

    private let panel: PetPanel
    private let view: PixelView

    private(set) var angle: CGFloat = 0        // 摆到多少度（弧度，正数 = 往右）
    private var spin: CGFloat = 0               // 角速度
    private var lift: CGFloat = CGFloat(StudyClockArt.h)   // 往上缩了几格（0 = 挂好了）
    private var liftV: CGFloat = 0
    private(set) var leaving = false
    private var particles: [Particle] = []

    private var isPressing = false
    private var dragging = false
    private var pressPoint = CGPoint.zero
    private var grabOffset: CGFloat = 0         // 按下时，鼠标方向和木牌角度差多少
    private var dragAngle: CGFloat = 0
    private var lastDragAt: CFTimeInterval = 0
    private var shakeEnergy: CGFloat = 0        // 摇得多用力（等着开始时用）

    private var mask: PixelGrid?
    private var shownSignature = ""
    private var pivotScreen = CGPoint.zero      // 钉子在屏幕上的位置（挂好时）

    private static let stiffness: CGFloat = 26  // 越大摆得越快
    private static let damping: CGFloat = 0.9   // 越大停得越快

    init(room: Playroom) {
        self.room = room
        let size = NSSize(width: CGFloat(StudyClockArt.w) * CatCanvas.pixelSize,
                          height: CGFloat(StudyClockArt.h) * CatCanvas.pixelSize)
        panel = PetPanel(size: size, level: PetPanel.Layer.top)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
    }

    // MARK: - 给外面用的

    /// 晃一下、冒星星和音符（换到下一段的时候）
    func ring() {
        spin += Bool.random() ? 3.2 : -3.2
        burst(.note, 4)
        burst(.sparkle, 6)
        room.requestFrame()
    }

    /// 拉回上面去，然后消失
    func leave() {
        leaving = true
        liftV = 30
        room.requestFrame()
    }

    /// 需要的帧率：在动 30；不动的时候每秒一两帧就够（只是秒数在变）
    var wantsFPS: Double {
        if isPressing || isSwinging || !particles.isEmpty { return 30 }
        return 2
    }

    private var isSwinging: Bool {
        abs(spin) > 0.02 || abs(angle) > 0.012 || lift > 0.05 || abs(liftV) > 0.05 || leaving
    }

    /// 在屏幕上占的范围（大概）
    var frame: CGRect { panel.frame }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat, area: CGRect) {
        // 钉子钉在可见区域的右上角（菜单栏下面），离右边留一点
        let px = area.maxX - 40 * ps - 24
        pivotScreen = CGPoint(x: px.rounded(), y: area.maxY.rounded())

        // 掉下来 / 收上去：像弹簧一样
        if leaving {
            liftV += 140 * dt
            lift += liftV * dt
            if lift > CGFloat(StudyClockArt.h) + 2 {
                panel.orderOut(nil)
                onGone?()
                return
            }
        } else {
            let accel: CGFloat = -70 * lift - 7 * liftV
            liftV += accel * dt
            lift += liftV * dt
            if abs(lift) < 0.05 && abs(liftV) < 0.05 { lift = 0; liftV = 0 }
        }

        if dragging {
            // 拖着的时候：角度跟着鼠标，同时算出角速度（松手要用）
            let target = clamp(dragAngle, -StudyClockArt.maxAngle, StudyClockArt.maxAngle)
            let d = target - angle
            if dt > 0 { spin = spin * 0.5 + (d / dt) * 0.5 }
            angle = target
            shakeEnergy = max(shakeEnergy * 0.9, abs(spin))
        } else {
            let acc: CGFloat = -Self.stiffness * sin(angle) - Self.damping * spin
            spin += acc * dt
            angle += spin * dt
            if abs(angle) > StudyClockArt.maxAngle {
                angle = angle > 0 ? StudyClockArt.maxAngle : -StudyClockArt.maxAngle
                spin = -spin * 0.4                     // 碰到头了：弹回来一点
            }
            if abs(spin) < 0.02 && abs(angle) < 0.012 { spin = 0; angle = 0 }
            shakeEnergy *= 0.9
        }

        // 还没开始：用力摇一摇就开始
        if shakeEnergy > 4.5, faceProvider?().phase == .ready {
            shakeEnergy = 0
            burst(.sparkle, 8)
            onShaken?()
        }

        if !particles.isEmpty {
            for i in particles.indices {
                particles[i].age += dt
                if particles[i].age > 0 {
                    particles[i].x += particles[i].vx * dt
                    particles[i].y += particles[i].vy * dt
                }
            }
            particles.removeAll { $0.age >= $0.life }
        }
    }

    /// 从木牌周围冒几个小东西
    private func burst(_ kind: Particle.Kind, _ count: Int) {
        for i in 0..<count {
            let x = CGFloat.random(in: 22...54)
            let p = Particle(kind: kind, x: x, y: CGFloat.random(in: 8...26),
                             vx: (x < 40 ? -1 : 1) * CGFloat.random(in: 3...9), vy: CGFloat.random(in: -2...5),
                             age: -CGFloat(i) * 0.08, life: CGFloat.random(in: 0.9...1.4))
            particles.append(p)
        }
    }

    // MARK: - 画

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let o = NSPoint(x: pivotScreen.x - StudyClockArt.pivot.x * ps,
                        y: pivotScreen.y - CGFloat(StudyClockArt.h) * ps)
        if panel.frame.origin != o { panel.setFrameOrigin(o) }
        if !panel.isVisible { panel.orderFrontRegardless() }

        let blink = Int(now * 1.5) % 2 == 0
        let face = faceProvider?() ?? StudyFace()
        let deg = Int((angle * 180 / .pi).rounded())
        let up = Int(lift.rounded())
        let signature = "\(face.seconds)|\(face.phase)|\(face.paused)|\(face.rounds)|\(Int(face.progress * 26))|\(face.phase == .ready && blink)|\(deg)|\(up)"
        guard signature != shownSignature || !particles.isEmpty else {
            panel.updatePassThrough(force: isPressing) { [weak self] x, y in self?.isSolid(x, y) ?? false }
            return
        }
        shownSignature = signature

        var f = face
        f.blink = face.phase == .ready && blink
        let g = StudyClockArt.draw(f, angle: CGFloat(deg) * .pi / 180)
        // 往上缩的时候，鼠标判断也跟着往上挪
        mask = shifted(g, up: up)
        var items: [DrawItem] = [DrawItem(image: g.makeImage(palette: room.art.palette), x: 0, y: CGFloat(up))]
        for p in particles where p.age >= 0 {
            let fade: CGFloat = max(0, 1 - pow(p.age / p.life, 3))
            items.append(DrawItem(image: room.art.particle(p.kind), x: floor(p.x), y: floor(p.y) + CGFloat(up), alpha: fade))
        }
        view.items = items
        view.needsDisplay = true
        panel.updatePassThrough(force: isPressing) { [weak self] x, y in self?.isSolid(x, y) ?? false }
    }

    private func shifted(_ g: PixelGrid, up: Int) -> PixelGrid {
        guard up != 0 else { return g }
        var out = PixelGrid(width: g.width, height: g.height)
        for y in 0..<g.height {
            for x in 0..<g.width {
                let ink = g[x, y - up]
                if ink != .clear { out[x, y] = ink }
            }
        }
        return out
    }

    private func isSolid(_ x: Int, _ y: Int) -> Bool {
        guard let m = mask else { return false }
        return m[x, y] != .clear
    }

    // MARK: - 鼠标

    /// 鼠标相对钉子的角度（正下方 = 0，往右 = 正）
    private func mouseAngle(_ p: CGPoint) -> CGFloat {
        let dx = p.x - pivotScreen.x
        let dy = pivotScreen.y - p.y
        return atan2(dx, max(8, dy))
    }

    func pixelMouseDown(_ v: PixelView, at p: CGPoint) {
        isPressing = true
        dragging = false
        pressPoint = p
        grabOffset = mouseAngle(p) - angle
        lastDragAt = CACurrentMediaTime()
    }

    /// 按住拖：木牌绕着钉子摆
    func pixelMouseDragged(_ v: PixelView, to p: CGPoint) {
        guard isPressing else { return }
        if !dragging {
            guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) > 4 else { return }
            dragging = true
        }
        dragAngle = mouseAngle(p) - grabOffset
        room.requestFrame()
    }

    func pixelMouseUp(_ v: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        if dragging {
            dragging = false
            spin = clamp(spin, -9, 9)           // 松手：带着刚才的速度荡出去
            room.requestFrame()
            return
        }
        // 点一下：从点的那边轻轻推一下
        let side: CGFloat = p.x < pivotScreen.x ? 1 : -1
        spin += side * 2.6
        if faceProvider?().phase == .ready {
            burst(.sparkle, 8)
            onShaken?()
        }
        room.requestFrame()
    }

    func pixelRightMouseDown(_ v: PixelView, with event: NSEvent) {
        spin += Bool.random() ? 1.2 : -1.2
        onRightClick?()
        room.requestFrame()
    }
}
