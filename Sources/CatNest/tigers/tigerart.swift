import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// 老虎的姿势
enum TigerPose: Hashable, CaseIterable {
    case stand      // 站着（2 帧，尾巴尖甩一甩）
    case walk       // 走路（4 帧）
    case sit        // 坐着（2 帧，尾巴尖甩一甩）
    case loaf       // 趴着，两只前爪伸在前面（2 帧，呼吸）
    case sleep      // 趴着睡，下巴搁在爪子上（2 帧，呼吸）
    case groom      // 趴着舔爪子（2 帧，舌头一进一出）
    case yawn       // 站着张大嘴打哈欠（第 0 帧张一点，第 1 帧张大）
    case happy      // 坐着眯眼笑（2 帧，头一点一点）
    case crouch     // 扑之前压低身子（2 帧，屁股扭一扭）
    case leap       // 扑出去 / 被拎着在空中（1 帧）
}

/// 画哪一帧
struct TigerKey: Hashable {
    var pose: TigerPose = .stand
    var frame = 0
    var facingLeft = false
}

/// 老虎的像素画：比猫大一圈，橙色身体、黑色条纹、白肚皮白脸颊，额头上一个"王"字。
/// 一律先画朝右的，朝左时整张翻过来。坐标原点在画布左下角
enum TigerArtist {
    static let width = 60
    static let height = 34
    static let foot = 1                 // 脚底那一行
    static let centerX = 30             // 身体中心线（pos.x 对准这一列的左边）

    /// 每个姿势有几帧
    static func frameCount(_ pose: TigerPose) -> Int {
        switch pose {
        case .walk: return 4
        case .leap: return 1
        default: return 2
        }
    }

    static func draw(_ key: TigerKey) -> PixelGrid {
        var g = PixelGrid(width: width, height: height)
        let f = key.frame % frameCount(key.pose)
        switch key.pose {
        case .stand: drawStanding(&g, legs: standLegs, tailFlick: f, mouth: 0)
        case .walk: drawStanding(&g, legs: walkLegs(f), tailFlick: f % 2, mouth: 0)
        case .yawn: drawStanding(&g, legs: standLegs, tailFlick: 0, mouth: f + 1)
        case .crouch: drawCrouch(&g, wiggle: f)
        case .leap: drawLeap(&g)
        case .sit: drawSit(&g, tailFlick: f, happy: false)
        case .happy: drawSit(&g, tailFlick: f, happy: true, nod: f)
        case .loaf: drawLying(&g, breath: f, head: .up)
        case .sleep: drawLying(&g, breath: f, head: .asleep)
        case .groom: drawLying(&g, breath: 0, head: .groom(tongue: f == 1))
        }
        if key.facingLeft { g.flipHorizontally() }
        return g
    }

    // MARK: - 部件

    /// 身体颜色：上面橙色、下面白肚皮；一条条竖着的黑纹
    private static func bodyInk(_ x: Int, _ y: Int, bellyBelow: Int, stripeXs: [Int], top: Int) -> Ink {
        if y < bellyBelow { return .white }
        for sx in stripeXs {
            // 从背上往下的条纹，越往下越细，稍微歪一点
            let depth = top - y
            if depth >= 0 && depth <= 4 && (x == sx + depth / 3 || (depth <= 1 && x == sx + 1)) { return .stripe }
        }
        return .base
    }

    /// 一条腿：x0 是左边，从 y0 往下画到脚底；最下面一行是爪子（浅一点）
    private static func leg(_ p: inout Part, x0: Int, top: Int, bottom: Int = foot, far: Bool) {
        guard top >= bottom else { return }
        for y in bottom...top {
            for x in x0...(x0 + 3) {
                var ink: Ink = far ? .shade : .base
                if y == bottom { ink = .whiteShade }
                if y == top - 2 && x == x0 + 1 { ink = .stripe }
                p.add(x, y, ink)
            }
        }
    }

    /// 尾巴：一串小圆点连起来，一节橙一节黑，尾巴尖是黑的
    private static func tail(_ g: inout PixelGrid, from a: (Double, Double), via b: (Double, Double), to c: (Double, Double)) {
        var p = Part()
        let steps = 14
        for i in 0...steps {
            let t = Double(i) / Double(steps)
            let x = (1 - t) * (1 - t) * a.0 + 2 * t * (1 - t) * b.0 + t * t * c.0
            let y = (1 - t) * (1 - t) * a.1 + 2 * t * (1 - t) * b.1 + t * t * c.1
            let ink: Ink = (i >= steps - 2 || (i / 2) % 2 == 1 && i > 2) ? .stripe : .base
            p.ellipse(cx: x, cy: y, rx: 1.2, ry: 1.2) { _, _ in ink }
        }
        g.stamp(p, outline: .silhouette)
    }

    /// 头：圆脸、两只圆耳朵、白脸颊和嘴巴、粉鼻子、额头一个"王"
    /// mouth：0 闭嘴，1 张一点，2 张大；eyes：睁开 / 闭上（一条线）/ 眯眼笑（弯弯的）
    enum Eyes { case open, closed, smile }
    private static func head(_ g: inout PixelGrid, cx: Int, cy: Int, eyes: Eyes = .open, mouth: Int = 0, tongue: Bool = false) {
        var ears = Part()
        for ex in [cx - 4, cx + 3] {
            ears.ellipse(cx: Double(ex), cy: Double(cy + 6), rx: 1.8, ry: 1.8) { x, y in
                y >= cy + 6 && abs(x - ex) <= 0 ? .innerEar : .base
            }
        }
        g.stamp(ears, outline: .full)
        var face = Part()
        face.ellipse(cx: Double(cx), cy: Double(cy), rx: 6.6, ry: 6.0) { x, y in
            // 脸颊两边各三道黑纹
            if (x <= cx - 5 || x >= cx + 5) && (y == cy || y == cy - 2) { return .stripe }
            return .base
        }
        g.stamp(face, outline: .full)
        // 白色的嘴巴和脸颊（朝右：嘴在右边）
        // 只涂在脸里面（不越过脸的描边）
        var muzzle = Part()
        muzzle.ellipse(cx: Double(cx + 3), cy: Double(cy - 3), rx: 4.2, ry: 2.6) { _, _ in .white }
        for p in muzzle.pixels where g[p.x, p.y] == .base || g[p.x, p.y] == .stripe { g[p.x, p.y] = .white }
        // 额头上的"王"：三横一竖
        for x in (cx - 3)...(cx + 1) {
            g[x, cy + 5] = .stripe
            g[x, cy + 3] = .stripe
        }
        g[cx - 1, cy + 4] = .stripe
        // 眼睛
        let ex = cx + 2, ey = cy
        switch eyes {
        case .open:
            g[ex, ey] = .eye
            g[ex, ey + 1] = .eye
            g[ex + 1, ey + 1] = .white
        case .closed:
            g[ex - 1, ey] = .lid
            g[ex, ey] = .lid
            g[ex + 1, ey] = .lid
        case .smile:
            g[ex - 1, ey] = .lid
            g[ex, ey + 1] = .lid
            g[ex + 1, ey] = .lid
        }
        // 鼻子和嘴
        let nx = cx + 6, ny = cy - 1
        g[nx, ny] = .nose
        g[nx - 1, ny] = .nose
        if mouth == 0 {
            g[nx - 1, ny - 2] = .outline
            g[nx, ny - 2] = .outline
        } else {
            let deep = mouth == 1 ? 1 : 3
            for y in (ny - 2 - deep)...(ny - 2) {
                for x in (nx - 3)...(nx) { g[x, y] = y == ny - 2 - deep ? .tongue : .eye }
            }
            for x in (nx - 4)...(nx + 1) { g[x, ny - 3 - deep] = .outline }
            g[nx - 3, ny - 1] = .white          // 上面一颗小尖牙
            g[nx, ny - 1] = .white
        }
        if tongue {
            g[nx + 1, ny - 3] = .tongue
            g[nx + 1, ny - 4] = .tongue
        }
        // 白胡须
        g[nx + 1, ny - 2] = .whiteShade
        g[nx + 2, ny - 1] = .whiteShade
    }

    // MARK: - 站着 / 走路 / 打哈欠

    typealias Legs = [(x: Int, far: Bool)]
    static let standLegs: Legs = [(17, true), (21, false), (34, true), (38, false)]

    /// 走路：远近两对腿错开着前后摆
    static func walkLegs(_ f: Int) -> Legs {
        let swing = [0, 2, 0, -2][f % 4]
        return [(17 - swing, true), (21 + swing, false), (34 + swing, true), (38 - swing, false)]
    }

    private static func drawStanding(_ g: inout PixelGrid, legs: Legs, tailFlick: Int, mouth: Int) {
        let flick = Double(tailFlick)
        tail(&g, from: (15, 16), via: (6, 18), to: (5 + flick, 25 - flick))
        var far = Part()
        for l in legs where l.far { leg(&far, x0: l.x, top: foot + 8, far: true) }
        g.stamp(far, outline: .full)
        let top = foot + 18
        var body = Part()
        body.ellipse(cx: 28, cy: Double(foot + 12), rx: 15, ry: 6.4) { x, y in
            bodyInk(x, y, bellyBelow: foot + 9, stripeXs: [18, 23, 28, 33], top: top)
        }
        g.stamp(body, outline: .full)
        var near = Part()
        for l in legs where !l.far { leg(&near, x0: l.x, top: foot + 8, far: false) }
        g.stamp(near, outline: .silhouette)
        head(&g, cx: 46, cy: foot + 17, mouth: mouth)
    }

    // MARK: - 压低身子 / 扑出去

    private static func drawCrouch(_ g: inout PixelGrid, wiggle: Int) {
        let w = Double(wiggle)
        tail(&g, from: (15, 11), via: (7, 9), to: (2, 8 + 2 * w))
        var far = Part()
        leg(&far, x0: 16 + wiggle, top: foot + 5, far: true)
        leg(&far, x0: 36, top: foot + 4, far: true)
        g.stamp(far, outline: .full)
        let top = foot + 13
        var body = Part()
        body.ellipse(cx: 28 + w * 0.5, cy: Double(foot + 8), rx: 15.5, ry: 5.2) { x, y in
            bodyInk(x, y, bellyBelow: foot + 5, stripeXs: [18, 23, 28, 33], top: top)
        }
        g.stamp(body, outline: .full)
        var near = Part()
        leg(&near, x0: 20 + wiggle, top: foot + 5, far: false)
        leg(&near, x0: 40, top: foot + 4, far: false)
        g.stamp(near, outline: .silhouette)
        head(&g, cx: 47, cy: foot + 10)
    }

    private static func drawLeap(_ g: inout PixelGrid) {
        tail(&g, from: (13, 16), via: (6, 17), to: (1, 21))
        var legs = Part()
        // 后腿往后蹬、前腿往前伸
        for (x, y, far) in [(10, foot + 8, true), (13, foot + 6, false), (42, foot + 9, true), (45, foot + 7, false)] {
            for yy in y...(y + 4) {
                for xx in x...(x + 3) { legs.add(xx, yy, yy == y ? .whiteShade : (far ? .shade : .base)) }
            }
        }
        g.stamp(legs, outline: .full)
        let top = foot + 19
        var body = Part()
        body.ellipse(cx: 28, cy: Double(foot + 14), rx: 17, ry: 5.0) { x, y in
            bodyInk(x, y, bellyBelow: foot + 11, stripeXs: [17, 22, 27, 32, 37], top: top)
        }
        g.stamp(body, outline: .full)
        head(&g, cx: 48, cy: foot + 18)
    }

    // MARK: - 坐着

    private static func drawSit(_ g: inout PixelGrid, tailFlick: Int, happy: Bool, nod: Int = 0) {
        // 尾巴从屁股后面沿着地面绕到前面
        tail(&g, from: (19, 3), via: (10, 1), to: (8 + Double(tailFlick), 5))
        var haunch = Part()
        haunch.ellipse(cx: 24, cy: Double(foot + 7), rx: 8.5, ry: 6.8) { x, y in
            bodyInk(x, y, bellyBelow: foot + 2, stripeXs: [19, 24], top: foot + 13)
        }
        g.stamp(haunch, outline: .full)
        var chest = Part()
        chest.ellipse(cx: 33, cy: Double(foot + 12), rx: 6.5, ry: 8.0) { x, y in
            x >= 35 && y < foot + 15 ? .white : bodyInk(x, y, bellyBelow: 0, stripeXs: [29], top: foot + 19)
        }
        g.stamp(chest, outline: .full)
        var front = Part()
        leg(&front, x0: 33, top: foot + 9, far: true)
        leg(&front, x0: 36, top: foot + 9, far: false)
        g.stamp(front, outline: .silhouette)
        head(&g, cx: 39, cy: foot + 22 - nod, eyes: happy ? .smile : .open)
    }

    // MARK: - 趴着 / 睡觉 / 舔爪子

    enum LyingHead { case up, asleep, groom(tongue: Bool) }

    private static func drawLying(_ g: inout PixelGrid, breath: Int, head h: LyingHead) {
        let b = Double(breath) * 0.4
        tail(&g, from: (13, 4), via: (5, 2), to: (2, 7))
        let top = foot + 11
        var body = Part()
        body.ellipse(cx: 26, cy: Double(foot + 5) + b * 0.5, rx: 15.5, ry: 4.8 + b) { x, y in
            bodyInk(x, y, bellyBelow: foot + 2, stripeXs: [16, 21, 26, 31], top: top)
        }
        g.stamp(body, outline: .full)
        // 两只前爪伸在前面
        var paws = Part()
        paws.rect(36, foot, 47, foot + 2, .base)
        paws.rect(45, foot, 48, foot + 1, .whiteShade)
        g.stamp(paws, outline: .full)
        switch h {
        case .up:
            head(&g, cx: 41, cy: foot + 10)
        case .asleep:
            head(&g, cx: 42, cy: foot + 7, eyes: .closed)
        case .groom(let tongue):
            head(&g, cx: 41, cy: foot + 8, eyes: .closed, tongue: tongue)
        }
    }
}

// MARK: - 图片缓存

/// 老虎的图片缓存（所有老虎长得一样，但每只一本也不贵）
final class TigerArtBook {
    let palette: Palette
    private var cache: [TigerKey: (image: CGImage, box: GridBox)] = [:]

    init(base: Palette) {
        palette = Self.palette(base: base)
    }

    /// 在玩具调色板的基础上换成老虎的颜色
    static func palette(base: Palette) -> Palette {
        base.with([
            (.base, RGB(hex: 0xF28C28)), (.stripe, RGB(hex: 0x2B2228)), (.shade, RGB(hex: 0xD27420)),
            (.white, RGB(hex: 0xFFF6E8)), (.whiteShade, RGB(hex: 0xF3DDBF)), (.outline, RGB(hex: 0x3A2418)),
            (.eye, RGB(hex: 0x2B2228)), (.lid, RGB(hex: 0x3A2418)), (.nose, RGB(hex: 0xE7849A)),
            (.innerEar, RGB(hex: 0xF7C9A8)), (.tongue, RGB(hex: 0xF0617F)),
        ])
    }

    func sprite(_ key: TigerKey) -> (image: CGImage, box: GridBox) {
        if let s = cache[key] { return s }
        let g = TigerArtist.draw(key)
        let s = (g.makeImage(palette: palette), g.boundingBox ?? GridBox(minX: 0, minY: 0, maxX: 0, maxY: 0))
        cache[key] = s
        return s
    }

    /// 坐着的样子，裁掉空白（选择卡片、面板头像）
    func portrait() -> CGImage? {
        TigerArtist.draw(TigerKey(pose: .sit)).makeCroppedImage(palette: palette)?.image
    }
}
