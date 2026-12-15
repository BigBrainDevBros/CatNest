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

/// 散步结束时交回去的结果
struct WalkResult {
    var seconds: Double         // 走了多久
    var completed: Bool         // 走满了没有
    var fish: Int               // 路上捡到几条小鱼干
    var fetches: Int            // 捡回来几次球
}

// MARK: - 草地上发生的事（只管逻辑，不管怎么画）

/// 遛狗的草地。你在左边牵着绳子一直往右走（画面跟着你），小狗在前面跑。
/// 路上会冒出小花（狗会去闻，有时闻出小鱼干）、蝴蝶（狗会去追）、网球（点一下扔出去，狗捡回来）、小鱼干（点一下捡起来）。
/// 单位是"草地像素"，y 向上，0 是画面最下面。
@MainActor
final class WalkScene {
    /// 路上的东西
    struct Thing {
        enum Kind { case flower, treat, ball, butterfly }
        var kind: Kind
        var x: CGFloat              // 世界坐标（不是屏幕坐标）
        var y: CGFloat
        var vx: CGFloat = 0
        var vy: CGFloat = 0
        var variant = 0             // 花的颜色
        var done = false            // 花被闻过了
        var age: Double = 0
    }

    /// 小狗现在在干什么
    enum Mode { case follow, sniff, chase, fetch, carry, petted, rest }

    static let width: CGFloat = 204
    static let height: CGFloat = 105
    static let pathY: CGFloat = 11              // 狗脚踩的那一行
    static let ownerOffset: CGFloat = 26        // 你（牵绳子的手）在画面左边第几格
    let duration: Double
    static let maxFish = 6                      // 一次散步最多捡几条小鱼干

    var cam: CGFloat = 0                        // 画面最左边对着世界的哪里
    var elapsed: Double = 0
    var finished = false
    var things: [Thing] = []
    var particles: [Particle] = []
    var fish = 0
    var fetches = 0

    // 小狗
    var dogX: CGFloat
    var dogFacingLeft = false
    var dogMoving: CGFloat = 0                  // 这一帧走了多快（决定走路还是跑的动画）
    var mode: Mode = .follow
    var modeUntil: Double = 0
    var target: Int?                            // 正在闻 / 追 / 捡的那个东西
    var carrying = false
    var hopUntil: Double = 0
    private var nextSpawnX: CGFloat = 70
    private var lookAround: Double = 0

    var owner: CGFloat { cam + Self.ownerOffset }

    init(duration: Double) {
        self.duration = duration
        dogX = Self.ownerOffset + 30
        // 一开始脚边就有一个球，让你知道可以扔
        things.append(Thing(kind: .ball, x: Self.ownerOffset + 52, y: Self.pathY))
        while nextSpawnX < Self.width + 40 { spawn() }
    }

    // MARK: 每帧

    func step(_ dt: Double) {
        let t = CGFloat(dt)
        elapsed += dt
        if !finished && elapsed >= duration {
            finished = true
            mode = .rest
            target = nil
            carrying = false
        }
        if !finished { cam += 10 * t }           // 你一直慢慢往右走
        while nextSpawnX < cam + Self.width + 40 { spawn() }

        stepThings(dt)
        stepDog(dt)
        // 掉到后面看不见的东西扔掉（叼着的球不扔）
        things.removeAll { $0.x < cam - 30 && !($0.kind == .ball && carrying) }
        for i in particles.indices {
            particles[i].age += t
            if particles[i].age > 0 {
                particles[i].x += particles[i].vx * t
                particles[i].y += particles[i].vy * t
            }
        }
        particles.removeAll { $0.age >= $0.life }
    }

    /// 在前面看不见的地方摆下一个东西
    private func spawn() {
        let x = nextSpawnX
        nextSpawnX += .random(in: 40...85)
        let r = Double.random(in: 0..<1)
        let hasBall = things.contains { $0.kind == .ball }
        if r < 0.5 {
            things.append(Thing(kind: .flower, x: x, y: 19, variant: Int.random(in: 0..<3)))
        } else if r < 0.72 {
            things.append(Thing(kind: .butterfly, x: x, y: .random(in: 26...44), vx: .random(in: -4...4)))
        } else if r < 0.84 && !hasBall {
            things.append(Thing(kind: .ball, x: x, y: Self.pathY))
        } else {
            things.append(Thing(kind: .treat, x: x, y: Self.pathY + 1))
        }
    }

    private func stepThings(_ dt: Double) {
        let t = CGFloat(dt)
        for i in things.indices {
            things[i].age += dt
            switch things[i].kind {
            case .butterfly:            // 忽上忽下地飘
                things[i].x += things[i].vx * t
                things[i].y = min(50, max(22, things[i].y + CGFloat(sin(things[i].age * 3)) * 8 * t + things[i].vy * t))
                things[i].vy *= 0.97
            case .ball:                 // 扔出去的球：抛物线、落地弹几下、慢慢停住
                guard !(carrying && target == i) else { continue }
                if things[i].y > Self.pathY || things[i].vy > 0 {
                    things[i].vy -= 140 * t
                    things[i].x += things[i].vx * t
                    things[i].y += things[i].vy * t
                    if things[i].y <= Self.pathY {
                        things[i].y = Self.pathY
                        things[i].vy = abs(things[i].vy) > 25 ? -things[i].vy * 0.45 : 0
                        things[i].vx *= 0.7
                    }
                } else if things[i].vx != 0 {
                    things[i].x += things[i].vx * t
                    things[i].vx *= 0.9
                    if abs(things[i].vx) < 2 { things[i].vx = 0 }
                }
            default:
                break
            }
        }
    }

    // MARK: 小狗

    private func stepDog(_ dt: Double) {
        let t = CGFloat(dt)
        var goal: CGFloat
        var fast = false
        switch mode {
        case .follow:
            goal = owner + 34 + CGFloat(sin(elapsed * 0.6)) * 8
            lookAround -= dt
            if lookAround <= 0 {
                lookAround = 0.3
                pickSomethingToDo()
            }
        case .sniff:
            guard let i = target, i < things.count else { mode = .follow; return stepDog(dt) }
            goal = things[i].x - (dogFacingLeft ? -8 : 8)
            if abs(dogX - goal) < 1.5 && modeUntil == 0 { modeUntil = elapsed + 2.2 }
            if modeUntil > 0 && elapsed >= modeUntil { finishSniff(i) }
            if dogX < owner - 14 { finishSniff(i) }                     // 绳子拉直了：不闻了，跟上
        case .chase:
            guard let i = target, i < things.count, elapsed < modeUntil else { mode = .follow; target = nil; return stepDog(dt) }
            goal = things[i].x
            fast = true
            if abs(dogX - goal) < 10 {
                hopUntil = elapsed + 0.3
                things[i].vx = 14                                        // 蝴蝶吓得往前飞
                things[i].vy = 10
            }
        case .fetch:
            guard let i = target, i < things.count, things[i].kind == .ball else { mode = .follow; target = nil; return stepDog(dt) }
            goal = things[i].x - (dogFacingLeft ? -7 : 7)
            fast = true
            if abs(dogX - goal) < 2 && things[i].y <= Self.pathY + 1 {
                carrying = true                                          // 叼起来
                mode = .carry
            }
        case .carry:
            goal = owner + 22
            fast = true
            if let i = target, i < things.count {
                things[i].x = dogX + (dogFacingLeft ? -7 : 7)
                things[i].y = Self.pathY + 7
            }
            if abs(dogX - goal) < 2 {                                    // 送回来了：放在你脚边，蹦一下
                if let i = target, i < things.count {
                    things[i].x = dogX + 9
                    things[i].y = Self.pathY
                    things[i].vx = 0
                    things[i].vy = 0
                }
                carrying = false
                target = nil
                fetches += 1
                dogFacingLeft = false
                hearts(2)
                mode = .petted
                modeUntil = elapsed + 0.9
            }
        case .petted:
            goal = dogX
            if elapsed >= modeUntil { mode = .follow }
        case .rest:
            goal = owner + 20
        }

        // 绳子有多长：不能跑到你后面太远，也不能离你太远（扔球时绳子放长）
        let maxAhead: CGFloat = (mode == .fetch || mode == .carry) ? 150 : 90
        goal = min(max(goal, owner - 10), owner + maxAhead)
        let d = goal - dogX
        let speed: CGFloat = fast || abs(d) > 26 ? 38 : 16
        let stepLen = min(abs(d), speed * t)
        if stepLen > 0.05 {
            dogX += d > 0 ? stepLen : -stepLen
            if abs(d) > 0.6 { dogFacingLeft = d < 0 }
        }
        dogMoving = stepLen / max(t, 0.001)
        if mode == .rest && abs(d) < 1 { dogFacingLeft = true }
    }

    /// 跟着走的时候，看看附近有没有好玩的
    private func pickSomethingToDo() {
        for (i, th) in things.enumerated() {
            let ahead = th.x - dogX
            switch th.kind {
            case .ball where !carrying && ahead > -10 && ahead < 45 && th.y <= Self.pathY && th.vx == 0 && abs(th.x - owner) > 30:
                // 路上碰到球：自己捡回来给你
                mode = .fetch
                target = i
                return
            case .flower where !th.done && ahead > 0 && ahead < 26 && Double.random(in: 0..<1) < 0.35:
                mode = .sniff
                target = i
                modeUntil = 0
                return
            case .butterfly where ahead > -5 && ahead < 40 && th.y < 40 && Double.random(in: 0..<1) < 0.25:
                mode = .chase
                target = i
                modeUntil = elapsed + 2.5
                return
            default:
                continue
            }
        }
    }

    private func finishSniff(_ i: Int) {
        if i < things.count {
            things[i].done = true
            // 有时候闻出一条小鱼干（就埋在花旁边）
            if Double.random(in: 0..<1) < 0.35 && fish + pendingTreats < Self.maxFish {
                things.append(Thing(kind: .treat, x: things[i].x + 6, y: Self.pathY + 1))
                sparkle(at: things[i].x + 6 - cam, y: Self.pathY + 6)
            }
        }
        mode = .follow
        target = nil
        modeUntil = 0
    }

    private var pendingTreats: Int { things.filter { $0.kind == .treat }.count }

    // MARK: 你点了什么

    /// p 是画面上的位置（草地像素）。返回 true = 点到了东西
    @discardableResult
    func click(at p: CGPoint) -> Bool {
        let wx = p.x + cam
        // 小鱼干：捡起来
        if let i = things.firstIndex(where: { $0.kind == .treat && abs($0.x - wx) < 6 && abs($0.y + 2 - p.y) < 6 }) {
            let th = things.remove(at: i)
            if let tgt = target, tgt > i { target = tgt - 1 } else if target == i { target = nil }
            if fish < Self.maxFish {
                fish += 1
                sparkle(at: th.x - cam, y: th.y + 4)
            }
            return true
        }
        // 地上的球：扔出去，狗追
        if !carrying, let i = things.firstIndex(where: { $0.kind == .ball && abs($0.x - wx) < 7 && abs($0.y + 2 - p.y) < 7 }) {
            guard !finished else { return true }
            things[i].vx = .random(in: 60...80)
            things[i].vy = .random(in: 50...65)
            things[i].y = max(things[i].y, Self.pathY + 0.5)
            mode = .fetch
            target = i
            hopUntil = elapsed + 0.3
            return true
        }
        // 小狗：摸摸
        if abs(wx - dogX) < 13 && p.y < Self.pathY + 22 {
            hearts(3)
            hopUntil = elapsed + 0.5
            if mode == .follow || mode == .rest { mode = finished ? .rest : .petted; modeUntil = elapsed + 0.8 }
            return true
        }
        return false
    }

    // MARK: 特效

    func hearts(_ n: Int) {
        for i in 0..<n {
            particles.append(Particle(kind: .heart, x: dogX - cam - 3 + .random(in: -5...5), y: Self.pathY + 18,
                                      vx: .random(in: -1.5...1.5), vy: .random(in: 7...10),
                                      age: -CGFloat(i) * 0.15, life: 1.2))
        }
    }

    private func sparkle(at x: CGFloat, y: CGFloat) {
        for i in 0..<3 {
            particles.append(Particle(kind: .sparkle, x: x - 3 + .random(in: -4...4), y: y,
                                      vx: .random(in: -3...3), vy: .random(in: 4...8),
                                      age: -CGFloat(i) * 0.1, life: 0.8))
        }
    }

    /// 小狗现在用哪个姿势
    func dogKey() -> DogKey {
        var key = DogKey(pose: .stand, frame: 0, facingLeft: dogFacingLeft)
        if elapsed < hopUntil {
            key.pose = .hop
            key.frame = Int(elapsed * 6) % 2
        } else if mode == .sniff && modeUntil > 0 {
            key.pose = .sniff
            key.frame = Int(elapsed * 3) % 2
        } else if carrying {
            key.pose = .carry
            key.frame = Int(elapsed * 12) % 4
        } else if dogMoving > 24 {
            key.pose = .run
            key.frame = Int(elapsed * 12) % 4
        } else if dogMoving > 3 {
            key.pose = .walk
            key.frame = Int(elapsed * 8) % 4
        } else if mode == .rest || finished {
            key.pose = .sit
            key.frame = Int(elapsed * 3) % 2
        } else {
            key.pose = .stand
            key.frame = Int(elapsed * 2) % 2
        }
        return key
    }
}

// MARK: - 草地的像素画（只画一次，之后反复用）

enum MeadowArt {
    /// 远处的山（160 格一循环）
    static func hills() -> PixelGrid {
        var g = PixelGrid(width: 160, height: 46)
        for x in 0..<160 {
            let a = Double(x) / 160 * 2 * Double.pi
            let far = Int(28 + 9 * sin(a) + 5 * sin(2 * a + 1))
            let near = Int(14 + 6 * sin(2 * a + 2.2) + 3 * sin(4 * a))
            for y in 0..<far { g[x, y] = .hill }
            for y in 0..<near { g[x, y] = .hillDark }
        }
        return g
    }

    /// 中间那一排树和灌木（200 格一循环）
    static func trees() -> PixelGrid {
        var g = PixelGrid(width: 200, height: 46)
        for (x, big) in [(34, true), (122, false), (178, false)] {
            var trunk = Part()
            trunk.rect(x - 1, 0, x + 1, big ? 12 : 8, .trunk)
            trunk.rect(x + 1, 0, x + 1, big ? 12 : 8, .trunkDark)
            g.stamp(trunk, outline: .full)
            var crown = Part()
            let cy = Double(big ? 22 : 15), rx = big ? 11.0 : 8.0, ry = big ? 10.0 : 7.5
            crown.ellipse(cx: Double(x), cy: cy, rx: rx, ry: ry) { px, py in
                let dx = Double(px - x), dy = Double(py) - cy
                return (dx > rx * 0.25 && dy < 0) || dx + dy > rx * 0.9 ? .leafDark : .leaf
            }
            g.stamp(crown, outline: .full)
        }
        for x in [78, 150] {
            var bush = Part()
            bush.ellipse(cx: Double(x), cy: 3, rx: 8, ry: 4.5) { px, py in py < 2 || px > x + 4 ? .leafDark : .leaf }
            g.stamp(bush, outline: .full)
        }
        return g
    }

    /// 地面：后面的草 + 中间的土路 + 前面的草（64 格一循环）
    static func ground() -> PixelGrid {
        var g = PixelGrid(width: 64, height: 28)
        for x in 0..<64 {
            for y in 0..<28 {
                let h = (x * 37 + y * 91) % 17
                let ink: Ink
                switch y {
                case 20...: ink = h == 0 ? .grassLight : .grass
                case 19: ink = .grassDark
                case 8...18: ink = h == 3 ? .dirtDark : .dirt
                case 7: ink = .grassDark
                default: ink = h == 5 ? .grassDark : .grass
                }
                g[x, y] = ink
            }
            if x % 7 == 2 { g[x, 28 - 1] = .grassLight; g[x, 26] = .grassLight }      // 后面草丛的小草尖
        }
        for (x, y, ink) in [(9, 24, Ink.flowerY), (31, 22, .flowerW), (50, 25, .flowerP), (20, 3, .flowerW), (44, 4, .flowerY)] {
            g[x, y] = ink                                                            // 草里的小野花
        }
        return g
    }

    /// 最前面的一丛丛草（画在狗前面，看起来有远近）
    static func tufts() -> PixelGrid {
        var g = PixelGrid(width: 90, height: 7)
        for x0 in [6, 40, 71] {
            var p = Part()
            for (dx, h) in [(0, 3), (1, 5), (2, 4), (3, 6), (4, 3), (5, 4)] {
                for y in 0..<h { p.add(x0 + dx, y, (dx + y) % 3 == 0 ? .grassDark : .grass) }
            }
            g.stamp(p, outline: .silhouette)
        }
        return g
    }

    static func flower(_ variant: Int) -> PixelGrid {
        let petal: Ink = [.flowerY, .flowerW, .flowerP][variant % 3]
        var g = PixelGrid(width: 7, height: 9)
        var p = Part()
        p.rect(3, 0, 3, 4, .leafDark)
        p.add(2, 2, .leaf)
        p.add(4, 1, .leaf)
        for (dx, dy) in [(0, 1), (-1, 0), (1, 0), (0, -1)] { p.add(3 + dx, 6 + dy, petal) }
        p.add(3, 6, petal == .flowerY ? .gold : .flowerY)
        g.stamp(p, outline: .silhouette)
        return g
    }

    static func ball() -> PixelGrid {
        var g = PixelGrid(width: 6, height: 6)
        var p = Part()
        p.ellipse(cx: 2.5, cy: 2.5, rx: 1.9, ry: 1.9) { x, y in x + y == 4 ? .ballLine : .ball }
        g.stamp(p, outline: .full)
        return g
    }

    static func butterfly(_ frame: Int) -> PixelGrid {
        var g = PixelGrid(width: 7, height: 6)
        var p = Part()
        p.rect(3, 1, 3, 3, .outline)
        let up = frame % 2 == 0
        for (x, y) in up ? [(1, 3), (2, 3), (1, 4), (2, 2), (4, 3), (5, 3), (5, 4), (4, 2)] : [(1, 2), (2, 2), (2, 3), (4, 2), (4, 3), (5, 2)] {
            p.add(x, y, (x + y) % 2 == 0 ? .flowerP : .flowerY)
        }
        g.stamp(p, outline: .none)
        return g
    }
}

// MARK: - 窗口

/// 遛狗的窗口：一个木框，上面是标题和计时，下面是草地。按住标题栏能拖着挪。
@MainActor
final class WalkController {
    var onFinish: (@MainActor (WalkResult) -> Void)?
    let scene: WalkScene
    private let panel: PetPanel
    private let view: WalkView
    private var timer: Timer?
    private var lastTick: CFTimeInterval = 0
    private var autoplay = false
    private var nextAuto: Double = 2

    init(dogName: String, book: DogArtBook, base: Palette, duration: Double) {
        scene = WalkScene(duration: duration)
        view = WalkView(frame: NSRect(origin: .zero, size: WalkView.size), scene: scene, dogName: dogName, book: book, base: base)
        panel = PetPanel(size: WalkView.size, level: PetPanel.Layer.menu)
        panel.contentView = view
        panel.ignoresMouseEvents = false
        panel.hasShadow = true
        view.onClose = { [unowned self] in self.close() }
        view.onDrag = { [unowned self] origin in self.panel.setFrameOrigin(origin) }
    }

    var isVisible: Bool { panel.isVisible }
    var frame: CGRect { panel.frame }

    /// 放在主屏幕中间偏下
    func show() {
        let vf = NSScreen.screens.first?.visibleFrame ?? .zero
        let s = WalkView.size
        panel.setFrameOrigin(NSPoint(x: (vf.midX - s.width / 2).rounded(), y: (vf.minY + vf.height * 0.42 - s.height / 2).rounded()))
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            panel.animator().alphaValue = 1
        }
        lastTick = CACurrentMediaTime()
        timer = makeTimer(1.0 / 30, tolerance: 0.004) { [unowned self] in self.tick() }
    }

    /// 测试用：自己点球、点小鱼干、摸狗
    func startAutoplay() { autoplay = true }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = min(max(now - lastTick, 0), 0.1)
        lastTick = now
        scene.step(dt)
        if autoplay && scene.elapsed >= nextAuto { autoClick() }
        view.needsDisplay = true
    }

    private func autoClick() {
        nextAuto = scene.elapsed + 1.5
        if let th = scene.things.first(where: { $0.kind == .treat && $0.x - scene.cam > 0 && $0.x - scene.cam < WalkScene.width }) {
            scene.click(at: CGPoint(x: th.x - scene.cam, y: th.y + 1))
            Log.debug("[遛狗演示] 捡小鱼干，一共 \(scene.fish) 条")
        } else if scene.mode == .follow, !scene.carrying,
                  let b = scene.things.first(where: { $0.kind == .ball && $0.x - scene.cam > 0 && $0.x - scene.cam < WalkScene.width && $0.vx == 0 }) {
            scene.click(at: CGPoint(x: b.x - scene.cam, y: b.y + 1))
            Log.debug("[遛狗演示] 扔球")
        } else if Int(scene.elapsed) % 7 == 0 {
            scene.click(at: CGPoint(x: scene.dogX - scene.cam, y: WalkScene.pathY + 6))
            Log.debug("[遛狗演示] 摸摸狗")
        }
        if scene.finished { after(2) { [weak self] in self?.close() } }
    }

    func close() {
        guard panel.isVisible else { return }
        timer?.invalidate()
        timer = nil
        panel.orderOut(nil)
        onFinish?(WalkResult(seconds: min(scene.elapsed, scene.duration), completed: scene.finished,
                             fish: scene.fish, fetches: scene.fetches))
    }

    deinit { timer?.invalidate() }
}

/// 遛狗窗口里画的东西。isFlipped = true：原点在左上角、y 向下（和商店面板一样）
final class WalkView: NSView {
    static let size = NSSize(width: 630, height: 372)
    private let u: CGFloat = 3                  // 一个草地像素 = 3pt
    private let headerH: CGFloat = 48
    var onClose: (() -> Void)?
    var onDrag: ((NSPoint) -> Void)?

    private let scene: WalkScene
    private let dogName: String
    private let book: DogArtBook
    private let hillsImg, treesImg, groundImg, tuftsImg, ballImg, fishImg, heartImg, sparkleImg: CGImage
    private let flowerImgs: [CGImage]
    private let butterflyImgs: [CGImage]
    private var dragOffset: NSPoint?
    private var pressedClose = false
    private var pressedHome = false

    private enum C {
        static let outline = NSColor(rgb: 0x2B2228)
        static let wood = NSColor(rgb: 0xB07A4F)
        static let woodLight = NSColor(rgb: 0xD29A68)
        static let paper = NSColor(rgb: 0xFFF4DF)
        static let text = NSColor(rgb: 0x4A3020)
        static let sub = NSColor(rgb: 0x93714F)
        static let accent = NSColor(rgb: 0xF0A04B)
        static let accentDark = NSColor(rgb: 0xC46F2A)
        static let button = NSColor(rgb: 0xFFE2A8)
        static let buttonShade = NSColor(rgb: 0xE5B565)
        static let sky = NSColor(rgb: 0x9FD4F5)
        static let skyLight = NSColor(rgb: 0xC9E8FA)
        static let cloud = NSColor(rgb: 0xFFFFFF)
        static let leash = NSColor(rgb: 0xE0414F)
        static let leashDark = NSColor(rgb: 0xA62A38)
        static let chip = NSColor(rgb: 0xFFF8EA)
    }

    init(frame: NSRect, scene: WalkScene, dogName: String, book: DogArtBook, base: Palette) {
        self.scene = scene
        self.dogName = dogName
        self.book = book
        hillsImg = MeadowArt.hills().makeImage(palette: base)
        treesImg = MeadowArt.trees().makeImage(palette: base)
        groundImg = MeadowArt.ground().makeImage(palette: base)
        tuftsImg = MeadowArt.tufts().makeImage(palette: base)
        ballImg = MeadowArt.ball().makeImage(palette: base)
        flowerImgs = (0..<3).map { MeadowArt.flower($0).makeImage(palette: base) }
        butterflyImgs = (0..<2).map { MeadowArt.butterfly($0).makeImage(palette: base) }
        let art = ToyArtBook()
        fishImg = art.particle(.fish)
        heartImg = art.particle(.heart)
        sparkleImg = art.particle(.sparkle)
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { fatalError("WalkView 不支持从 storyboard 创建") }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// 草地在窗口里的位置
    private var sceneRect: NSRect {
        NSRect(x: 3 * u, y: headerH, width: WalkScene.width * u, height: WalkScene.height * u)
    }
    private var closeRect: NSRect { NSRect(x: bounds.width - 36, y: 13, width: 21, height: 21) }
    private var homeRect: NSRect { NSRect(x: bounds.width - 150, y: 10, width: 104, height: 28) }

    // MARK: 画

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.imageInterpolation = .none
        let b = bounds
        // 木框 + 纸
        fillCut(b, C.outline)
        fillCut(b.insetBy(dx: u, dy: u), C.wood)
        NSRect(x: b.minX + 2 * u, y: b.minY + u, width: b.width - 4 * u, height: u).paint(C.woodLight)
        fillCut(NSRect(x: 3 * u, y: 3 * u, width: b.width - 6 * u, height: headerH - 4 * u), C.paper)

        drawSky()
        drawStrip(hillsImg, parallax: 0.2, y: 24)
        drawStrip(treesImg, parallax: 0.5, y: 22)
        drawStrip(groundImg, parallax: 1, y: 0)
        let cam = scene.cam
        for (i, th) in scene.things.enumerated() {
            let x = th.x - cam
            switch th.kind {
            case .flower: put(flowerImgs[th.variant], x: x - 3, y: th.y)
            case .butterfly: put(butterflyImgs[Int(th.age * 8) % 2], x: x - 3, y: th.y)
            case .treat:
                put(fishImg, x: x - CGFloat(fishImg.width) / 2, y: th.y + CGFloat(Int(th.age * 3) % 2))
            case .ball:
                if !(scene.carrying && scene.target == i) { put(ballImg, x: x - 3, y: th.y - 1) }   // 叼在嘴里的球画在狗身上
            }
        }
        drawLeash()
        let key = scene.dogKey()
        let dog = book.sprite(key)
        let cx = CGFloat(key.facingLeft ? DogArtist.width - DogArtist.centerX : DogArtist.centerX)
        put(dog.image, x: (scene.dogX - cam - cx).rounded(), y: WalkScene.pathY - CGFloat(DogArtist.foot))
        drawStrip(tuftsImg, parallax: 1.25, y: 0)
        for p in scene.particles where p.age >= 0 {
            let img = p.kind == .heart ? heartImg : sparkleImg
            put(img, x: p.x.rounded(.down), y: p.y.rounded(.down), alpha: max(0, 1 - pow(p.age / p.life, 3)))
        }
        // 草地四边盖一道深色描边
        let s = sceneRect
        C.outline.setFill()
        NSRect(x: s.minX - u, y: s.minY - u, width: s.width + 2 * u, height: u).fill()
        drawHeader()
        if scene.elapsed < 9 && !scene.finished { drawHint() }
        if scene.finished { drawDoneBanner() }
    }

    private func drawSky() {
        let s = sceneRect
        C.skyLight.setFill()
        s.fill()
        C.sky.setFill()
        NSRect(x: s.minX, y: s.minY + s.height * 0.35, width: s.width, height: s.height * 0.65).fill()
        // 几朵慢慢飘的云
        for (i, base) in [(0, 20.0), (1, 95.0), (2, 160.0)] {
            let span = WalkScene.width + 50
            var x = CGFloat(base) - (scene.cam * 0.08 + CGFloat(scene.elapsed) * 1.5).truncatingRemainder(dividingBy: span)
            if x < -40 { x += span }
            let y = CGFloat(80 + (i % 2) * 9)
            C.cloud.setFill()
            for (dx, dy, w, h) in [(0, 0, 22, 4), (4, 4, 12, 3), (14, 3, 6, 3)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                sceneFill(x + dx, y + dy, w, h)
            }
        }
    }

    /// 一条会横着滚动的风景（图片首尾相接）
    private func drawStrip(_ img: CGImage, parallax: CGFloat, y: CGFloat) {
        let w = CGFloat(img.width)
        var x = -((scene.cam * parallax).truncatingRemainder(dividingBy: w))
        if x > 0 { x -= w }
        while x < WalkScene.width {
            put(img, x: x.rounded(), y: y)
            x += w
        }
    }

    /// 在草地坐标 (x, y)（左下角，草地像素）画一张图；超出草地的部分剪掉
    private func put(_ img: CGImage, x: CGFloat, y: CGFloat, alpha: CGFloat = 1) {
        let W = WalkScene.width, H = WalkScene.height
        let iw = CGFloat(img.width), ih = CGFloat(img.height)
        let x0 = max(0, x), x1 = min(W, x + iw)
        let y0 = max(0, y), y1 = min(H, y + ih)
        guard x1 > x0, y1 > y0 else { return }
        var image = img
        if x0 > x || x1 < x + iw || y0 > y || y1 < y + ih {
            // 图片的第 0 行在最上面
            let crop = CGRect(x: (x0 - x).rounded(), y: (y + ih - y1).rounded(), width: (x1 - x0).rounded(), height: (y1 - y0).rounded())
            guard crop.width > 0, crop.height > 0, let c = img.cropping(to: crop) else { return }
            image = c
        }
        let s = sceneRect
        let r = NSRect(x: s.minX + x0.rounded() * u, y: s.maxY - y1.rounded() * u,
                       width: CGFloat(image.width) * u, height: CGFloat(image.height) * u)
        NSImage(cgImage: image, size: r.size).draw(in: r, from: .zero, operation: .sourceOver, fraction: alpha,
                                                   respectFlipped: true, hints: [.interpolation: NSNumber(value: NSImageInterpolation.none.rawValue)])
    }

    /// 在草地坐标里填一块颜色（颜色先 setFill），超出草地的部分剪掉
    private func sceneFill(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        let x0 = max(0, x), x1 = min(WalkScene.width, x + w)
        let y0 = max(0, y), y1 = min(WalkScene.height, y + h)
        guard x1 > x0, y1 > y0 else { return }
        let s = sceneRect
        NSRect(x: s.minX + x0.rounded() * u, y: s.maxY - y1.rounded() * u, width: (x1 - x0).rounded() * u, height: (y1 - y0).rounded() * u).fill()
    }

    /// 牵引绳：从画面上边（你的手）垂下来，弯一点，连到狗的脖子
    private func drawLeash() {
        let key = scene.dogKey()
        let m = book.sprite(key).mouth
        let cx = CGFloat(key.facingLeft ? DogArtist.width - DogArtist.centerX : DogArtist.centerX)
        // 脖子在嘴后面、低一点的地方
        let neckX = scene.dogX - scene.cam - cx + m.x + (key.facingLeft ? 4 : -4)
        let neckY = WalkScene.pathY - CGFloat(DogArtist.foot) + m.y - 1
        let hand = CGPoint(x: WalkScene.ownerOffset - 6, y: WalkScene.height + 2)
        let dist = hypot(neckX - hand.x, neckY - hand.y)
        let sag = max(0, 60 - dist * 0.35)                     // 离得近绳子就松一点、垂下来
        let n = Int(dist / 1.2) + 2
        var last: (Int, Int)?
        for i in 0...n {
            let t = CGFloat(i) / CGFloat(n)
            let x = hand.x + (neckX - hand.x) * t
            let y = hand.y + (neckY - hand.y) * t - sag * 4 * t * (1 - t) * 0.5
            let cell = (Int(x.rounded()), Int(y.rounded()))
            if let l = last, l == cell { continue }
            last = cell
            (i % 5 == 0 ? C.leashDark : C.leash).setFill()
            sceneFill(CGFloat(cell.0), CGFloat(cell.1), 1, 1)
        }
    }

    private func drawHeader() {
        let title = L10n.tr("Walking \(dogName)", "和\(dogName)去散步", "和\(dogName)去散步")
        draw(title, at: NSPoint(x: 18, y: 14), font: InfoPanelView.font(18, .bold), color: C.text)
        // 右边：捡到的小鱼干、时间（或"回家"按钮）、×
        let total = Int(scene.duration), now = min(Int(scene.elapsed), total)
        var right = closeRect.minX - 14
        if scene.finished {
            let r = homeRect
            fillCut(r, C.outline)
            let inner = r.insetBy(dx: u, dy: u)
            inner.paint(pressedHome ? C.buttonShade : C.button)
            NSRect(x: inner.minX, y: inner.maxY - u, width: inner.width, height: u).paint(C.buttonShade)
            let t = NSAttributedString(string: L10n.tr("Go home", "回家", "回家"), attributes: [.font: InfoPanelView.font(14, .bold), .foregroundColor: C.text])
            let sz = t.size()
            t.draw(at: NSPoint(x: r.midX - sz.width / 2, y: r.midY - sz.height / 2 - 1))
            right = r.minX - 14
        } else {
            let time = NSAttributedString(string: String(format: "%d:%02d / %d:%02d", now / 60, now % 60, total / 60, total % 60),
                                          attributes: [.font: InfoPanelView.font(14, .bold), .foregroundColor: C.sub])
            let sz = time.size()
            time.draw(at: NSPoint(x: right - sz.width, y: 17))
            right -= sz.width + 16
        }
        let fish = NSAttributedString(string: "🐟 +\(scene.fish)", attributes: [.font: InfoPanelView.font(15, .bold), .foregroundColor: C.accentDark])
        fish.draw(at: NSPoint(x: right - fish.size().width, y: 15))
        // ×
        let color = pressedClose ? C.accentDark : C.sub
        let r = closeRect
        for i in 1...5 {
            NSRect(x: r.minX + CGFloat(i) * u, y: r.minY + CGFloat(i) * u, width: u, height: u).paint(color)
            NSRect(x: r.minX + CGFloat(6 - i) * u, y: r.minY + CGFloat(i) * u, width: u, height: u).paint(color)
        }
        // 进度条（标题栏下沿一条细线）
        let s = sceneRect
        let k = CGFloat(min(1, scene.elapsed / scene.duration))
        NSRect(x: s.minX, y: s.minY - 2 * u, width: s.width * k, height: u).paint(C.accent)
    }

    private func drawHint() {
        let text = L10n.tr("Click the ball to throw it · click fish treats to pick them up · click your dog to pet it",
                           "点地上的球扔出去 · 点小鱼干捡起来 · 点小狗摸摸它",
                           "點地上的球丟出去 · 點小魚乾撿起來 · 點小狗摸摸牠")
        let t = NSAttributedString(string: text, attributes: [.font: InfoPanelView.font(12, .bold), .foregroundColor: C.text])
        let sz = t.size()
        let s = sceneRect
        let chip = NSRect(x: (s.midX - sz.width / 2 - 12).rounded(), y: s.minY + 10, width: (sz.width + 24).rounded(), height: 26)
        fillCut(chip, C.outline)
        fillCut(chip.insetBy(dx: u, dy: u), C.chip)
        t.draw(at: NSPoint(x: chip.minX + 12, y: chip.midY - sz.height / 2))
    }

    private func drawDoneBanner() {
        let text = L10n.tr("Walk done! \(dogName) is happy and tired.", "散步完成！\(dogName)玩得很开心", "散步完成！\(dogName)玩得很開心")
        let t = NSAttributedString(string: text, attributes: [.font: InfoPanelView.font(15, .bold), .foregroundColor: C.text])
        let sz = t.size()
        let s = sceneRect
        let chip = NSRect(x: (s.midX - sz.width / 2 - 16).rounded(), y: s.minY + 14, width: (sz.width + 32).rounded(), height: 32)
        fillCut(chip, C.outline)
        fillCut(chip.insetBy(dx: u, dy: u), C.chip)
        t.draw(at: NSPoint(x: chip.minX + 16, y: chip.midY - sz.height / 2))
    }

    private func fillCut(_ r: NSRect, _ color: NSColor) {
        color.setFill()
        NSRect(x: r.minX + u, y: r.minY, width: r.width - 2 * u, height: r.height).fill()
        NSRect(x: r.minX, y: r.minY + u, width: r.width, height: r.height - 2 * u).fill()
    }

    private func draw(_ s: String, at p: NSPoint, font: NSFont, color: NSColor) {
        NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color]).draw(at: p)
    }

    // MARK: 鼠标：点草地上的东西 / 拖标题栏挪窗口 / × 和"回家"

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if closeRect.insetBy(dx: -4, dy: -4).contains(p) {
            pressedClose = true
        } else if scene.finished && homeRect.contains(p) {
            pressedHome = true
        } else if p.y < headerH, let w = window {
            let m = NSEvent.mouseLocation
            dragOffset = NSPoint(x: m.x - w.frame.minX, y: m.y - w.frame.minY)
        } else if sceneRect.contains(p) {
            let s = sceneRect
            scene.click(at: CGPoint(x: (p.x - s.minX) / u, y: (s.maxY - p.y) / u))
        }
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let off = dragOffset else { return }
        let m = NSEvent.mouseLocation
        onDrag?(NSPoint(x: (m.x - off.x).rounded(), y: (m.y - off.y).rounded()))
    }

    override func mouseUp(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if pressedClose && closeRect.insetBy(dx: -4, dy: -4).contains(p) { onClose?() }
        if pressedHome && homeRect.contains(p) { onClose?() }
        pressedClose = false
        pressedHome = false
        dragOffset = nil
        needsDisplay = true
    }

    override func rightMouseDown(with event: NSEvent) {}
}

#if canImport(AppKit) && !WINSHIM
extension WalkView {
    /// 开发用：跑几秒草地，把窗口画成一张 PNG
    @MainActor static func exportPreview(look: DogLook, seconds: Double, to path: String) {
        let base = ToyArtBook().palette
        let scene = WalkScene(duration: 180)
        var t = 0.0
        while t < seconds {
            scene.step(1.0 / 30)
            t += 1.0 / 30
        }
        let view = WalkView(frame: NSRect(origin: .zero, size: size), scene: scene, dogName: "豆豆",
                            book: DogArtBook(look: look, base: base), base: base)
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = size
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        print("遛狗窗口预览已导出到 \(path)")
    }
}
#endif
