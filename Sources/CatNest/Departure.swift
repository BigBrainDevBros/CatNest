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

/// "去喵星"的动画：
/// 告别（坐好、冒爱心）→ 飞碟从天上降下来 → 光柱亮起、猫被慢慢吸上去 → 飞碟带着它飞走。
/// 由 Playroom 每帧调用 step / render，播完后调用 onDone。
@MainActor
final class Departure {
    enum Phase { case farewell, descend, rise, flyAway, done }

    let cat: CatController
    unowned let room: Playroom
    /// 播完了（猫已经从屏幕上消失）
    var onDone: (@MainActor () -> Void)?

    private(set) var phase = Phase.farewell
    private var phaseStart: CFTimeInterval
    private let ps = CatCanvas.pixelSize
    private let panel: PetPanel
    private let view: PixelView
    private let ufoImage: CGImage
    private let beamImage: CGImage
    private let ground: CGPoint             // 猫出发时站的地方
    private var ufoPos = CGPoint.zero       // 飞碟底边中点
    private var hoverY: CGFloat             // 飞碟悬停的高度
    private var beamOn = false
    private var shownBeam: Bool?
    private var nextSparkAt: CFTimeInterval = 0

    static let ufoSize = (w: 30, h: 13)
    static let beamHeight = 70              // 光柱有多长（像素格）= 飞碟悬停在猫头顶多高

    init(cat: CatController, room: Playroom, now: CFTimeInterval) {
        self.cat = cat
        self.room = room
        phaseStart = now
        ground = cat.pos
        hoverY = cat.pos.y + CGFloat(Self.beamHeight) * ps
        let palette = room.art.palette
        ufoImage = Self.ufo().makeImage(palette: palette)
        beamImage = Self.beam().makeImage(palette: palette)
        let size = NSSize(width: CGFloat(Self.ufoSize.w) * ps, height: CGFloat(Self.ufoSize.h + Self.beamHeight) * ps)
        panel = PetPanel(size: size, level: PetPanel.Layer.top)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view

        // 猫放下手里所有的事，坐好，看着你
        cat.cleanupPlay()
        cat.dropPlans()
        cat.inCondo = false
        cat.vel = .zero
        cat.leavingRising = false
        if cat.isShowing, cat.cursorTargetX() != nil { cat.facingLeft = NSEvent.mouseLocation.x < cat.pos.x }
        cat.setActivity(.leaving, now)
        cat.happyUntil = now + 30
        cat.spawnHearts(8)
        // 别的猫转过来送它
        for other in room.cats where other !== cat && other.isIdle {
            other.facingLeft = cat.pos.x < other.pos.x
            other.spawnHearts(2)
            other.setActivity(.sitting, now, duration: 9)
        }
        let top = NSScreen.screens.first { $0.frame.contains(cat.pos) }?.frame.maxY ?? (cat.pos.y + 900)
        ufoPos = CGPoint(x: cat.pos.x, y: max(top + 20, hoverY + 200))
        Log.debug("\(cat.name) 要去喵星了：告别")
    }

    private func enter(_ p: Phase, _ now: CFTimeInterval) {
        phase = p
        phaseStart = now
        Log.debug("去喵星：\(p)")
    }

    func step(now: CFTimeInterval, dt: CGFloat) {
        let t = now - phaseStart
        switch phase {
        case .farewell:                         // 坐着告别 3 秒
            if now >= nextSparkAt {
                nextSparkAt = now + 0.7
                cat.spawnHearts(1)
            }
            if t >= 3 { enter(.descend, now) }
        case .descend:                          // 飞碟降下来，越接近越慢
            let dy = ufoPos.y - hoverY
            ufoPos.y -= max(60, dy * 3) * dt
            if ufoPos.y <= hoverY {
                ufoPos.y = hoverY
                beamOn = true
                cat.leavingRising = true
                enter(.rise, now)
            }
        case .rise:                             // 光柱把猫吸上去，一路冒星星
            cat.pos.y += (40 + CGFloat(t) * 90) * dt
            cat.pos.x = ground.x + sin(CGFloat(t) * 5) * 2
            if now >= nextSparkAt, let box = cat.currentBox {
                nextSparkAt = now + 0.12
                cat.particles.append(Particle(kind: .sparkle, x: CGFloat(box.minX) + .random(in: 0...CGFloat(box.width)),
                                              y: CGFloat(box.minY) + .random(in: 0...4), vx: 0, vy: -10, age: 0, life: 0.7))
            }
            if cat.pos.y + cat.catHeight * 0.6 >= hoverY {
                cat.retire()                    // 进飞碟了
                beamOn = false
                enter(.flyAway, now)
            }
        case .flyAway:                          // 晃两下，然后斜着飞走
            if t < 0.6 {
                ufoPos.x = ground.x + sin(CGFloat(t) * 30) * 3
            } else {
                let k = CGFloat(t - 0.6)
                ufoPos.x += (200 + k * 1400) * dt
                ufoPos.y += (300 + k * 2600) * dt
            }
            if t > 2.0 {
                panel.orderOut(nil)
                enter(.done, now)
                onDone?()
            }
        case .done:
            break
        }
    }

    func render(hidden: Bool) {
        guard !hidden, phase != .done else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        if beamOn != shownBeam {
            shownBeam = beamOn
            var items: [DrawItem] = []
            if beamOn {
                items.append(DrawItem(image: beamImage, x: CGFloat(Self.ufoSize.w - 16) / 2, y: 0, alpha: 0.35))
            }
            items.append(DrawItem(image: ufoImage, x: 0, y: CGFloat(Self.beamHeight)))
            view.items = items
            view.needsDisplay = true
        }
        // 窗口的底边 = 光柱的底；飞碟画在窗口最上面
        let origin = NSPoint(x: (ufoPos.x - panel.frame.width / 2).rounded(),
                             y: (ufoPos.y - CGFloat(Self.beamHeight) * ps).rounded())
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    // MARK: - 画

    /// 一只带猫耳朵的小飞碟
    static func ufo() -> PixelGrid {
        let (w, h) = ufoSize
        var g = PixelGrid(width: w, height: h)
        let cx = w / 2
        var dome = Part()                               // 玻璃罩 + 两只猫耳朵
        dome.roundRect(cx - 5, 5, cx + 4, 9, radius: 2) { x, y in (x == cx - 3 && y == 8) ? .bubbleShine : .bubble }
        for (ex, dir) in [(cx - 5, 1), (cx + 4, -1)] {
            dome.add(ex, 10, .bubble)
            dome.add(ex + dir, 10, .bubble)
            dome.add(ex, 11, .bubble)
        }
        g.stamp(dome, outline: .full)
        var body = Part()                               // 碟身 + 一圈小灯
        body.roundRect(cx - 12, 2, cx + 11, 5, radius: 2) { x, y in
            if y == 4 && (x - cx + 12) % 4 == 1 { return .gold }
            return y == 5 ? .mouseGray : (y == 2 ? .mouseDark : .mouseGray)
        }
        body.rect(cx - 4, 1, cx + 3, 1, .mouseDark)     // 底下发光的口
        g.stamp(body, outline: .full)
        g[cx - 2, 1] = .goldLight
        g[cx - 1, 1] = .goldLight
        g[cx, 1] = .goldLight
        g[cx + 1, 1] = .goldLight
        return g
    }

    /// 光柱：上窄下宽的一道黄光
    static func beam() -> PixelGrid {
        let h = beamHeight
        var g = PixelGrid(width: 16, height: h)
        var p = Part()
        for y in 0..<h {
            let half = 7 - (y * 4 / h)                  // 底下宽 7，顶上宽 3
            for x in (8 - half)..<(8 + half) { p.add(x, y, (x + y) % 5 == 0 ? .bubbleShine : .goldLight) }
        }
        g.stamp(p, outline: .none)
        return g
    }
}
