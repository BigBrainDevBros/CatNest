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

/// 猫爬架上猫能待的一个地方（平台、猫窝、吊床……）。坐标单位是像素格，相对爬架画布的左下角。
struct TreeSpot {
    enum Kind { case platform, roof, condo, hammock, bed, top }
    let id: Int
    let kind: Kind
    let piece: Int          // 买到第几块（从 0 数）才有这个地方
    let minX: Int           // 猫能站的左右范围
    let maxX: Int
    let y: Int              // 猫脚底在第几行
    let from: Int?          // 从哪个地方蹦上来（nil = 从地上）
}

/// 猫爬架：在商店里一块一块买，一共七块，越往上越高。
///
/// 1 底座 + 剑麻柱 + 矮平台（猫会在柱子上磨爪子）
/// 2 小猫窝（钻进去睡觉，门口会露出眼睛）
/// 3 吊床平台（下面挂着吊床，躺上去会晃）
/// 4 挂毛球的平台（毛球能拍，会荡来荡去）
/// 5 瞭望台
/// 6 软垫床（先踩奶再睡）
/// 7 顶层王座（站在最高处左右张望）
///
/// 爬架放在柜子右边，按住可以左右拖着换位置。猫怎么在上面玩见 CatTreeBehavior.swift。
@MainActor
final class CatTree: PixelMouseHandler {
    unowned let room: Playroom
    /// 一格像素多大（全屏小屋里会放大，见 RoomLayout.swift）
    var ps: CGFloat { room.buildingPixel }

    static let maxPieces = 7
    static let canvas = (w: 44, h: 110)
    static let anchorX = 21                 // 画布上第几格的左边线对准 pos.x（剑麻柱的正中间）

    /// 每一块的名字（商店里显示"下一层是什么"）
    static func pieceName(_ i: Int) -> String {
        switch i {
        case 0: return L10n.tr("base & scratching post", "底座和磨爪柱", "底座和磨爪柱")
        case 1: return L10n.tr("cat condo", "小猫窝", "小貓窩")
        case 2: return L10n.tr("hammock deck", "吊床平台", "吊床平台")
        case 3: return L10n.tr("pom-pom deck", "毛球平台", "毛球平台")
        case 4: return L10n.tr("lookout", "瞭望台", "瞭望台")
        case 5: return L10n.tr("cushion bed", "软垫床", "軟墊床")
        default: return L10n.tr("top throne", "顶层王座", "頂層王座")
        }
    }

    /// 每一块要多少小鱼干：越往上越贵
    static let prices = [50, 80, 120, 170, 230, 300, 380]

    static let allSpots: [TreeSpot] = [
        TreeSpot(id: 0, kind: .platform, piece: 0, minX: 5, maxX: 23, y: 15, from: nil),
        TreeSpot(id: 1, kind: .roof, piece: 1, minX: 20, maxX: 38, y: 31, from: 0),
        TreeSpot(id: 2, kind: .condo, piece: 1, minX: 27, maxX: 31, y: 17, from: nil),
        TreeSpot(id: 3, kind: .hammock, piece: 2, minX: 8, maxX: 15, y: 37, from: 1),
        TreeSpot(id: 4, kind: .platform, piece: 2, minX: 4, maxX: 22, y: 46, from: 1),
        TreeSpot(id: 5, kind: .platform, piece: 3, minX: 20, maxX: 38, y: 60, from: 4),
        TreeSpot(id: 6, kind: .platform, piece: 4, minX: 6, maxX: 22, y: 74, from: 5),
        TreeSpot(id: 7, kind: .bed, piece: 5, minX: 22, maxX: 34, y: 89, from: 6),
        TreeSpot(id: 8, kind: .top, piece: 6, minX: 13, maxX: 29, y: 102, from: 7),
    ]
    static let condoID = 2
    static let roofID = 1
    static let hammockID = 3
    /// 毛球挂在哪（毛球平台底下），绳子多长
    static let ballAnchor = (x: 35, y: 57)
    static let ballLength = 9.0

    /// 已经买了几块（0 = 还没有爬架）
    private(set) var pieces: Int
    /// 爬架离"地面左端"（柜子右边）多远（pt）；nil = 默认位置
    var offset: CGFloat?
    var pos = CGPoint.zero                  // 底座正中间（剑麻柱底下）
    private var velY: CGFloat = 0
    private var placed = false
    private var groundMinX: CGFloat = 0
    private var groundMaxX: CGFloat = 0

    // 毛球：一个单摆。angle = 绳子偏离竖直方向的角度（弧度），向右为正
    private var ballAngle = 0.0
    private var ballSpin = 0.0
    private var particles: [Particle] = []
    private var growUntil: CFTimeInterval = 0
    private var grownPiece = -1

    private let panel: PetPanel
    private let view: PixelView
    private var baseKey = ""
    private var baseImage: CGImage?
    private var mask: PixelGrid?             // 现在画出来的样子，用来判断鼠标点没点在爬架上
    private var ballCache: [Int: CGImage] = [:]

    private var isPressing = false
    private var pressPoint = CGPoint.zero
    private var dragging = false
    private var grabDX: CGFloat = 0
    /// 爬架被拖到了新位置（AppDelegate 用来存档）
    var onMoved: (@MainActor () -> Void)?

    init(room: Playroom, pieces: Int, offset: Double?) {
        self.room = room
        self.pieces = min(max(pieces, 0), Self.maxPieces)
        self.offset = offset.map { CGFloat($0) }
        let size = NSSize(width: CGFloat(Self.canvas.w) * CatCanvas.pixelSize, height: CGFloat(Self.canvas.h) * CatCanvas.pixelSize)
        panel = PetPanel(size: size, level: PetPanel.Layer.toys)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
    }

    // MARK: - 查询

    /// 在地上、看得见（单独藏起来的时候猫不会上去）
    var exists: Bool { pieces > 0 && !room.isTucked(.tree) }
    var isFull: Bool { pieces >= Self.maxPieces }
    var nextPrice: Int? { isFull ? nil : Self.prices[pieces] }
    var hasBall: Bool { pieces > 3 }
    var isDragged: Bool { dragging }
    var isMoving: Bool { dragging || abs(ballSpin) > 0.05 || abs(ballAngle) > 0.03 || CACurrentMediaTime() < growUntil }
    var wantsFrames: Bool { !particles.isEmpty }

    /// 现在有的地方
    var spots: [TreeSpot] { Self.allSpots.filter { $0.piece < pieces } }
    func spot(_ id: Int) -> TreeSpot? { Self.allSpots.first { $0.id == id && $0.piece < pieces } }

    /// 画布左下角在屏幕上的位置
    private var origin: CGPoint {
        CGPoint(x: pos.x - CGFloat(Self.anchorX) * ps, y: pos.y - CGFloat(ToyArtist.foot) * ps)
    }

    /// 某个地方在屏幕上的范围：猫中心能站的左右范围，和脚底的高度
    func rect(of id: Int) -> (minX: CGFloat, maxX: CGFloat, y: CGFloat)? {
        guard !room.hidden, exists, placed, let s = spot(id) else { return nil }
        let o = origin
        return (o.x + CGFloat(s.minX) * ps, o.x + CGFloat(s.maxX + 1) * ps, o.y + CGFloat(s.y) * ps)
    }

    /// 剑麻柱在屏幕上的 x（猫磨爪子要走到它旁边）
    var trunkX: CGFloat { pos.x }
    /// 爬架左右两边（猫从上面跳下来要落在外面，别落到平台上）
    var leftEdge: CGFloat { origin.x + 3 * ps }
    var rightEdge: CGFloat { origin.x + 40 * ps }
    /// 新手教程 / 气泡指着它
    var frame: CGRect {
        let top = (Self.allSpots.filter { $0.piece < pieces }.map(\.y).max() ?? 4) + 6
        return CGRect(x: leftEdge, y: pos.y, width: rightEdge - leftEdge, height: CGFloat(top) * ps)
    }

    /// 毛球现在在屏幕上的位置
    var ballPoint: CGPoint {
        let o = origin
        let l = Self.ballLength
        return CGPoint(x: o.x + (CGFloat(Self.ballAnchor.x) + 0.5 + CGFloat(sin(ballAngle) * l)) * ps,
                       y: o.y + (CGFloat(Self.ballAnchor.y) - CGFloat(cos(ballAngle) * l)) * ps)
    }

    /// 某只猫现在站在哪个地方（不在爬架上就是 nil）
    static func spotID(of cat: CatController) -> Int? {
        if case .tree(let id, _) = cat.surface { return id }
        return nil
    }

    /// 这个地方现在有没有别的猫（正在蹦过来的也算）
    func occupant(of id: Int, except cat: CatController? = nil) -> CatController? {
        room.cats.first { $0 !== cat && (Self.spotID(of: $0) == id || $0.treeGoal == id) && $0.activity != .dragged }
    }

    /// 躺在吊床上的猫左右晃几格（-1、0、1）
    func hammockSway(_ now: CFTimeInterval) -> Int {
        guard occupant(of: Self.hammockID) != nil else { return 0 }
        return [0, 1, 0, -1][Int(now / 0.7) % 4]
    }

    // MARK: - 买新的一块

    /// 加一块：晃一下，新的那一层冒星星
    func addPiece() {
        guard !isFull else { return }
        pieces += 1
        grownPiece = pieces - 1
        growUntil = CACurrentMediaTime() + 0.8
        baseKey = ""
        if let s = Self.allSpots.last(where: { $0.piece == pieces - 1 }) {
            for _ in 0..<14 {
                particles.append(Particle(kind: .sparkle, x: CGFloat.random(in: CGFloat(s.minX)...CGFloat(s.maxX)),
                                          y: CGFloat(s.y) + .random(in: -3...4), vx: .random(in: -4...4), vy: .random(in: 3...9),
                                          age: -CGFloat.random(in: 0...0.4), life: 1.1))
            }
        }
        Log.debug("猫爬架加了一块：\(Self.pieceName(pieces - 1))（\(pieces)/\(Self.maxPieces)）")
        room.requestFrame()
    }

    /// 直接设成几块（测试用；拆掉爬架时设成 0）
    func setPieces(_ n: Int) {
        pieces = min(max(n, 0), Self.maxPieces)
        baseKey = ""
    }

    /// 切换房间主题后刷新爬架缓存
    func invalidateArt() {
        baseKey = ""
        baseImage = nil
        ballCache.removeAll()
    }

    /// 一键整理：把爬架中心摆到 x（存成相对地面左边的偏移，之后慢慢滑过去）
    func place(centerX x: CGFloat, ground: Floor) {
        offset = x - ground.minX
    }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat, ground: Floor) {
        groundMinX = ground.minX
        groundMaxX = ground.maxX
        let half = CGFloat(Self.anchorX) * ps
        let lo = ground.minX + half - 2 * ps
        let hi = max(lo, ground.maxX - CGFloat(Self.canvas.w - Self.anchorX) * ps)
        let wantX = clamp(ground.minX + (offset ?? (half + 24)), lo, hi)
        if !placed {
            pos = CGPoint(x: wantX, y: ground.y)
            placed = true
        }
        if !dragging {
            let dx = wantX - pos.x
            let slide = 300 * dt
            pos.x = abs(dx) <= slide ? wantX : pos.x + (dx > 0 ? slide : -slide)
        }
        if pos.y > ground.y + 0.5 {                 // 地面变低（进了全屏）：掉下去
            velY -= Physics.gravity * dt
            pos.y = max(ground.y, pos.y + velY * dt)
            if pos.y == ground.y { velY = 0 }
        } else {
            pos.y = ground.y
            velY = 0
        }

        // 毛球：单摆 + 一点阻力
        if hasBall {
            let g = 9.0 * 9.0                        // 摆得快一点，看起来更轻
            ballSpin += (-g * sin(ballAngle) - 1.6 * ballSpin) * Double(dt)
            ballAngle = clamp(ballAngle + ballSpin * Double(dt), -1.1, 1.1)
            if abs(ballSpin) < 0.02 && abs(ballAngle) < 0.01 { ballSpin = 0; ballAngle = 0 }
        }
        // 小星星、剑麻碎屑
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

    /// 拍一下毛球。dir = 往哪边拍（+1 向右，-1 向左）
    func swatBall(_ dir: Double) {
        guard hasBall else { return }
        ballSpin += dir * .random(in: 3.5...5.5)
        let b = ballPoint, o = origin
        for _ in 0..<2 {
            particles.append(Particle(kind: .sparkle, x: (b.x - o.x) / ps - 1, y: (b.y - o.y) / ps,
                                      vx: .random(in: -5...5), vy: .random(in: 2...6), age: 0, life: 0.6))
        }
        room.requestFrame()
    }

    /// 磨爪子时，柱子上掉下来一点剑麻碎屑
    func scratchFluff(side: CGFloat) {
        particles.append(Particle(kind: .leaf, x: CGFloat(Self.anchorX) + side * 2.5 - 1, y: .random(in: 8...13),
                                  vx: side * .random(in: 2...5), vy: .random(in: -6...(-2)), age: 0, life: 0.9))
    }

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden, exists, placed else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let wiggle: CGFloat = now < growUntil ? (Int(now * 16) % 2 == 0 ? 1 : -1) : 0
        let o = origin
        let frameOrigin = NSPoint(x: (o.x + wiggle).rounded(), y: o.y.rounded())
        panel.fit(view, cells: Self.canvas, pixel: ps)
        if panel.frame.origin != frameOrigin { panel.setFrameOrigin(frameOrigin) }
        if !panel.isVisible { panel.orderFrontRegardless() }

        // 猫窝门口的眼睛：有猫在里面醒着就睁眼（偶尔眨一下），睡着了就闭眼
        var eyes = 0
        if let c = room.cats.first(where: { $0.inCondo }) {
            let blink = Int(now * 10) % 37 == 0
            eyes = (c.activity == .sleeping || blink) ? 2 : 1
        }
        let sway = hammockSway(now)
        let key = "\(pieces)|\(eyes)|\(sway)"
        if key != baseKey {
            baseKey = key
            let grid = Self.draw(pieces: pieces, eyes: eyes, sway: sway)
            mask = grid
            baseImage = grid.makeImage(palette: room.art.palette)
        }
        var items: [DrawItem] = []
        if let img = baseImage { items.append(DrawItem(image: img, x: 0, y: 0)) }
        if hasBall {
            let k = Int((ballAngle / 0.1).rounded())
            let img = ballCache[k] ?? {
                let i = Self.ballGrid(angle: Double(k) * 0.1).makeImage(palette: room.art.palette)
                ballCache[k] = i
                return i
            }()
            items.append(DrawItem(image: img, x: CGFloat(Self.ballAnchor.x - Self.ballBox / 2), y: CGFloat(Self.ballAnchor.y - Self.ballBox + 1)))
        }
        for p in particles where p.age >= 0 {
            items.append(DrawItem(image: room.art.particle(p.kind), x: floor(p.x), y: floor(p.y),
                                  scale: p.kind == .leaf ? 0.5 : 1, alpha: max(0, 1 - pow(p.age / p.life, 3))))
        }
        view.items = items
        view.needsDisplay = true
        panel.updatePassThrough(force: isPressing, pixel: ps) { [weak self] x, y in self?.isSolid(x, y) ?? false }
    }

    /// 这一格上有没有东西（爬架本身或者毛球）
    private func isSolid(_ x: Int, _ y: Int) -> Bool {
        if let m = mask, m[x, y] != .clear { return true }
        if hasBall {
            let b = ballPoint, o = origin
            let bx = (b.x - o.x) / ps, by = (b.y - o.y) / ps
            return abs(CGFloat(x) + 0.5 - bx) < 2.5 && abs(CGFloat(y) + 0.5 - by) < 2.5
        }
        return false
    }

    // MARK: - 画

    static let ballBox = 22

    /// 毛球和绳子。画布宽 ballBox，挂点在最上面一行的正中间
    static func ballGrid(angle: Double) -> PixelGrid {
        let n = ballBox
        var g = PixelGrid(width: n, height: n)
        let ax = n / 2, ay = n - 1
        let bx = Double(ax) + sin(angle) * ballLength, by = Double(ay) - cos(angle) * ballLength
        var rope = Part()
        rope.line(ax, ay, Int(bx.rounded()), Int(by.rounded()), .woodDark)
        g.stamp(rope, outline: .none)
        var ball = Part()
        ball.ellipse(cx: bx, cy: by - 1, rx: 1.6, ry: 1.6) { x, y in (x + y) % 3 == 0 ? .pink : .yarn }
        g.stamp(ball, outline: .full)
        return g
    }

    /// 画出前 pieces 块。eyes：0 猫窝里没猫，1 睁眼，2 闭眼。sway：吊床往哪边晃
    static func draw(pieces: Int, eyes: Int = 0, sway: Int = 0) -> PixelGrid {
        var g = PixelGrid(width: canvas.w, height: canvas.h)
        guard pieces > 0 else { return g }
        let foot = ToyArtist.foot
        let tops = [12, 30, 45, 59, 73, 87, 101]
        let trunkTop = tops[min(pieces, maxPieces) - 1]

        // 剑麻柱：一圈一圈缠着麻绳
        var trunk = Part()
        trunk.roundRect(19, foot + 2, 22, trunkTop, radius: 0) { x, y in
            if y % 3 == 0 { return .sisalDark }
            return x == 22 ? .sisalDark : .sisal
        }
        g.stamp(trunk, outline: .full)

        // 底座：一块厚木板，两头有小脚
        var base = Part()
        base.rect(6, foot + 1, 36, foot + 2, .wood)
        base.rect(7, foot + 2, 35, foot + 2, .woodLight)
        base.rect(7, foot, 9, foot, .woodDark)
        base.rect(33, foot, 35, foot, .woodDark)
        g.stamp(base, outline: .full)

        /// 一块平台：上面铺地毯，下面是木板
        func platform(_ x0: Int, _ x1: Int, top: Int) {
            var p = Part()
            p.rect(x0, top - 1, x1, top - 1, .woodDark)
            p.roundRect(x0, top, x1, top, radius: 0) { x, _ in (x - x0) % 4 == 1 ? .clothDark : .cloth }
            g.stamp(p, outline: .full)
        }

        platform(5, 23, top: 14)                                  // 1 矮平台

        if pieces >= 2 {                                          // 2 小猫窝：一个铺地毯的小箱子，圆门
            var box = Part()
            box.roundRect(21, 16, 37, 28, radius: 0) { x, y in
                if (x - 26) * (x - 26) + 0 < 0 { return .cloth }
                return (x + y) % 7 == 0 ? .clothDark : .cloth
            }
            g.stamp(box, outline: .full)
            // 圆门：黑漆漆的洞
            for y in 17...24 {
                for x in 26...32 {
                    let dx = Double(x) - 29, dy = Double(y) - 20.5
                    if y <= 21 || dx * dx / 12.5 + dy * dy / 12.5 <= 1.05 { g[x, y] = .outline }
                }
            }
            if eyes == 1 {                                        // 黑暗里两只发光的眼睛
                g[28, 20] = .goldLight; g[30, 20] = .goldLight
                g[28, 21] = .gold; g[30, 21] = .gold
            } else if eyes == 2 {                                 // 闭着眼：两条弯弯的线
                g[27, 20] = .mouseGray; g[28, 20] = .mouseGray
                g[30, 20] = .mouseGray; g[31, 20] = .mouseGray
            }
            platform(20, 38, top: 30)                             // 猫窝的屋顶也能站
        }

        if pieces >= 3 {                                          // 3 吊床平台
            platform(4, 22, top: 45)
            var ham = Part()
            let s = sway
            ham.line(6, 43, 8 + s, 36, .woodDark)                 // 两根绳子
            ham.line(17, 43, 15 + s, 36, .woodDark)
            g.stamp(ham, outline: .none)
            var cloth = Part()                                    // 布兜
            cloth.rect(8 + s, 36, 15 + s, 36, .yarnLight)
            cloth.rect(9 + s, 35, 14 + s, 35, .yarn)
            cloth.rect(10 + s, 34, 13 + s, 34, .yarnDark)
            g.stamp(cloth, outline: .full)
        }

        if pieces >= 4 {                                          // 4 毛球平台（毛球单独画，会荡）
            platform(20, 38, top: 59)
            g[ballAnchor.x, ballAnchor.y] = .woodDark             // 挂钩
        }

        if pieces >= 5 {                                          // 5 瞭望台：边上有一圈小栏杆
            platform(6, 22, top: 73)
            var rail = Part()
            for x in stride(from: 6, through: 22, by: 4) { rail.rect(x, 74, x, 76, .woodDark) }
            rail.rect(6, 77, 22, 77, .wood)
            g.stamp(rail, outline: .none)
        }

        if pieces >= 6 {                                          // 6 软垫床：粉色的圆边小床
            platform(20, 36, top: 87)
            var bed = Part()
            bed.rect(22, 88, 34, 88, .pink)
            bed.roundRect(20, 88, 22, 91, radius: 1) { _, _ in .heart }
            bed.roundRect(34, 88, 36, 91, radius: 1) { _, _ in .heart }
            g.stamp(bed, outline: .full)
            g[21, 90] = .heartLight; g[35, 90] = .heartLight
        }

        if pieces >= 7 {                                          // 7 顶层王座：金边平台 + 小旗子
            var top = Part()
            top.rect(13, 100, 29, 100, .woodDark)
            top.roundRect(13, 101, 29, 101, radius: 0) { x, _ in x % 3 == 0 ? .goldLight : .gold }
            g.stamp(top, outline: .full)
            var flag = Part()
            flag.rect(30, 101, 30, 108, .woodDark)
            flag.rect(31, 105, 35, 108, .heart)
            flag.rect(31, 107, 33, 108, .heartLight)
            g.stamp(flag, outline: .full)
        }
        return g
    }

    // MARK: - 鼠标

    func pixelMouseDown(_ v: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
        grabDX = p.x - pos.x
        dragging = false
    }

    /// 按住拖动：整个爬架左右挪（猫站在上面也会跟着走）
    func pixelMouseDragged(_ v: PixelView, to p: CGPoint) {
        guard isPressing else { return }
        if !dragging {
            guard abs(p.x - pressPoint.x) > 6, !nearBall(pressPoint) else { return }
            dragging = true
        }
        let half = CGFloat(Self.anchorX) * ps
        let lo = groundMinX + half - 2 * ps
        let hi = max(lo, groundMaxX - CGFloat(Self.canvas.w - Self.anchorX) * ps)
        pos.x = clamp(p.x - grabDX, lo, hi)
        offset = pos.x - groundMinX
        room.requestFrame()
    }

    func pixelMouseUp(_ v: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        if dragging {
            dragging = false
            Log.debug("猫爬架挪到了新位置")
            onMoved?()
            room.requestFrame()
            return
        }
        guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 6 else { return }
        if nearBall(p) {                                          // 点毛球：荡起来，猫会过来拍
            swatBall(p.x < ballPoint.x ? 1 : -1)
            room.ballPoked()
        } else if isOnCondoDoor(p), let c = room.cats.first(where: { $0.inCondo }) {
            c.knockedOnCondo(CACurrentMediaTime())                // 敲敲猫窝：猫探头出来
        } else {
            room.treeClicked()                                    // 点爬架：叫一只闲着的猫上来玩
        }
    }

    func pixelRightMouseDown(_ v: PixelView, with event: NSEvent) {
        room.onThingRightClick?(.tree, panel.frame)
    }

    private func nearBall(_ p: CGPoint) -> Bool {
        hasBall && hypot(p.x - ballPoint.x, p.y - ballPoint.y) < 4 * ps
    }

    /// 屏幕上的点在不在猫窝的门上（拖猫过来松手、或者敲门）
    func isOnCondoDoor(_ p: CGPoint) -> Bool {
        guard pieces >= 2, placed else { return false }
        let o = origin
        return CGRect(x: o.x + 23 * ps, y: o.y + 15 * ps, width: 13 * ps, height: 13 * ps).contains(p)
    }
}
