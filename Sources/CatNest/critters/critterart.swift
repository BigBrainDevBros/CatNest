import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// 小动物的种类：小鸟和仓鼠（个子小，共用一套代码）
enum CritterKind: String, Codable, CaseIterable {
    case bird, hamster

    var displayName: String {
        switch self {
        case .bird: return L10n.tr("Little Bird", "小鸟", "小鳥")
        case .hamster: return L10n.tr("Hamster", "仓鼠", "倉鼠")
        }
    }
}

/// 小动物的姿势
enum CritterPose: Hashable, CaseIterable {
    case stand      // 待着，东张西望（2 帧）
    case move       // 小鸟蹦、仓鼠跑（4 帧）
    case eat        // 小鸟啄地、仓鼠抱着瓜子啃（2 帧）
    case groom      // 梳毛 / 洗脸（2 帧）
    case sleep      // 团成一个球（2 帧，呼吸）
    case sing       // 小鸟张嘴唱歌；仓鼠站起来闻一闻（2 帧）
    case happy      // 眯眼笑（2 帧）
    case air        // 小鸟扇翅膀；仓鼠被拎着蹬腿（4 帧）
}

/// 画哪一帧
struct CritterKey: Hashable {
    var kind: CritterKind
    var pose: CritterPose = .stand
    var frame = 0
    var facingLeft = false
}

/// 小鸟和仓鼠的像素画。一律先画朝右的，朝左时整张翻过来。坐标原点在画布左下角
enum CritterArtist {
    static let width = 26
    static let height = 22
    static let foot = 1                 // 脚底那一行
    static let centerX = 13             // 身体中心线（pos.x 对准这一列的左边）

    static func frameCount(_ pose: CritterPose) -> Int {
        pose == .move || pose == .air ? 4 : 2
    }

    static func draw(_ key: CritterKey) -> PixelGrid {
        var g = PixelGrid(width: width, height: height)
        let f = key.frame % frameCount(key.pose)
        switch key.kind {
        case .bird: drawBird(&g, key.pose, f)
        case .hamster: drawHamster(&g, key.pose, f)
        }
        if key.facingLeft { g.flipHorizontally() }
        return g
    }

    private enum Eyes { case open, closed, smile }

    private static func eye(_ g: inout PixelGrid, _ x: Int, _ y: Int, _ e: Eyes) {
        switch e {
        case .open:
            g[x, y] = .eye
            g[x, y + 1] = .eye
        case .closed:
            g[x - 1, y] = .lid
            g[x, y] = .lid
        case .smile:
            g[x - 1, y] = .lid
            g[x, y + 1] = .lid
            g[x + 1, y] = .lid
        }
    }

    // MARK: - 小鸟

    private static func drawBird(_ g: inout PixelGrid, _ pose: CritterPose, _ f: Int) {
        let flying = pose == .air
        // 蹦：第 1、2 帧离地
        let lift = flying ? 3 : (pose == .move && (f == 1 || f == 2) ? 2 : 0)
        let base = foot + lift
        let asleep = pose == .sleep
        let puff = asleep ? Double(f) * 0.4 : 0

        // 尾巴
        var tail = Part()
        for i in 0..<5 {
            tail.add(7 - i, base + 5 - i / 2, .shade)
            tail.add(7 - i, base + 4 - i / 2, .stripe)
        }
        g.stamp(tail, outline: .full)
        // 远处那边的翅膀（飞的时候才看得见）
        if flying { wing(&g, base: base, frame: f, far: true) }
        // 脚：飞的时候收起来
        if !flying && !asleep {
            for x in [11, 14] {
                g[x, base] = .knob
                g[x, base + 1] = .knob
                g[x + 1, base] = .knob
            }
        }
        // 身体：背上深、肚皮浅
        var body = Part()
        body.ellipse(cx: 12, cy: Double(base + (asleep ? 5 : 6)), rx: 5.2 + puff, ry: 4.4 + puff) { x, y in
            x + (base + 6 - y) >= 14 ? .white : .base
        }
        g.stamp(body, outline: .full)

        // 头在哪
        var hx = 16, hy = base + 11
        var eyes = Eyes.open
        switch pose {
        case .eat: if f == 1 { hx = 18; hy = base + 6 } else { hy = base + 10 }
        case .groom: hx = 13; hy = base + 10 - f; eyes = .closed
        case .sleep: hx = 15; hy = base + 8; eyes = .closed
        case .happy: hy = base + 11 - f; eyes = .smile
        case .stand: hy = base + 11 - (f == 1 ? 1 : 0)
        case .sing: hy = base + 11 + f
        case .move, .air: break
        }
        var head = Part()
        head.ellipse(cx: Double(hx), cy: Double(hy), rx: 3.7, ry: 3.5) { x, y in
            x >= hx + 1 && y <= hy - 1 ? .white : .base
        }
        g.stamp(head, outline: .full)
        // 头顶一小撮毛
        g[hx - 1, hy + 4] = .shade
        g[hx - 2, hy + 5] = .shade
        eye(&g, hx + 1, hy, eyes)
        g[hx + 2, hy - 1] = .blush
        // 嘴
        if pose == .groom {
            g[hx - 4, hy - 1] = .knob           // 扭过头去梳背上的毛
            g[hx - 5, hy - 2] = .knob
        } else if pose == .eat && f == 1 {
            g[hx + 3, hy - 3] = .knob
            g[hx + 3, hy - 4] = .knob
        } else {
            g[hx + 4, hy] = .knob
            g[hx + 5, hy] = .knob
            if pose == .sing && f == 1 {
                g[hx + 4, hy - 1] = .tongue
                g[hx + 4, hy - 2] = .knob
                g[hx + 5, hy + 1] = .knob
            } else {
                g[hx + 4, hy - 1] = .knob
            }
        }
        // 近处的翅膀
        if flying {
            wing(&g, base: base, frame: f, far: false)
        } else {
            var w = Part()
            w.ellipse(cx: 10, cy: Double(base + 6), rx: 3.4, ry: 2.4) { x, y in
                y <= base + 5 || x <= 7 ? .stripe : .shade
            }
            for p in w.pixels where g[p.x, p.y] != .clear { g[p.x, p.y] = p.ink }
        }
    }

    /// 张开的翅膀：0 举高，1 和 3 放平，2 压低
    private static func wing(_ g: inout PixelGrid, base: Int, frame: Int, far: Bool) {
        var w = Part()
        let x0 = far ? 13 : 9
        let y0 = base + 8
        for i in 0..<7 {
            let y: Int
            switch frame {
            case 0: y = y0 + i
            case 2: y = y0 - 1 - i
            default: y = y0
            }
            let half = i < 4 ? 2 : 1
            let x = x0 - i / 2
            for x in (x - half)...(x + half) { w.add(x, y, i >= 5 || x == x0 - i / 2 - half ? .stripe : (far ? .stripe : .shade)) }
        }
        if frame == 1 || frame == 3 {           // 放平：往后伸的一条厚翅膀
            w = Part()
            for i in 0..<9 {
                for y in (y0 - (i < 6 ? 1 : 0))...(y0 + 1) { w.add(x0 + 2 - i, y, y == y0 - 1 || i >= 7 || far ? .stripe : .shade) }
            }
        }
        // 压低时别伸到画布外面
        var fit = Part()
        for p in w.pixels where p.y >= foot && p.y < height - 1 && p.x > 0 { fit.add(p.x, p.y, p.ink) }
        g.stamp(fit, outline: .full)
    }

    // MARK: - 仓鼠

    private static func drawHamster(_ g: inout PixelGrid, _ pose: CritterPose, _ f: Int) {
        switch pose {
        case .move: drawHamsterRun(&g, f)
        case .sleep: drawHamsterBall(&g, f)
        case .stand: drawHamsterSit(&g, nod: f, eyes: .open, paws: .down)
        case .eat: drawHamsterSit(&g, nod: 0, eyes: .open, paws: .seed(f == 1))
        case .groom: drawHamsterSit(&g, nod: 0, eyes: .closed, paws: .face(f == 1))
        case .sing: drawHamsterSit(&g, nod: -f, eyes: .open, paws: .chest)
        case .happy: drawHamsterSit(&g, nod: f, eyes: .smile, paws: .chest)
        case .air: drawHamsterSit(&g, nod: 0, eyes: .open, paws: .kick(f))
        }
    }

    private static func ears(_ g: inout PixelGrid, _ hx: Int, _ hy: Int) {
        var p = Part()
        for ex in [hx - 3, hx + 2] {
            p.ellipse(cx: Double(ex), cy: Double(hy + 4), rx: 1.5, ry: 1.5) { x, y in
                x == ex && y == hy + 5 ? .innerEar : .base
            }
        }
        g.stamp(p, outline: .full)
    }

    /// 脸：圆圆的，鼓鼓的白腮帮子
    private static func hamsterHead(_ g: inout PixelGrid, _ hx: Int, _ hy: Int, _ e: Eyes, cheeks: Double = 0) {
        ears(&g, hx, hy)
        var face = Part()
        face.ellipse(cx: Double(hx), cy: Double(hy), rx: 5.2 + cheeks, ry: 4.4) { x, y in
            y <= hy - 1 && x >= hx - 1 ? .white : (x >= hx - 1 && x <= hx && y >= hy + 2 ? .stripe : .base)
        }
        g.stamp(face, outline: .full)
        eye(&g, hx + 2, hy, e)
        g[hx + 4, hy - 1] = .nose
        g[hx + 5, hy - 1] = .nose
        g[hx + 1, hy - 2] = .blush
        g[hx + 4, hy - 3] = .lid
    }

    private static func drawHamsterRun(_ g: inout PixelGrid, _ f: Int) {
        let bob = f % 2
        let swing = [0, 1, 0, -1][f]
        var feet = Part()
        for (i, x) in [6, 9, 14, 17].enumerated() {
            let s = i % 2 == 0 ? swing : -swing
            feet.rect(x + s, foot, x + 1 + s, foot + 1, .nose)
        }
        g.stamp(feet, outline: .full)
        g[2, foot + 4] = .nose                  // 短短的尾巴
        g[1, foot + 4] = .outline
        g[2, foot + 5] = .outline
        g[2, foot + 3] = .outline
        var body = Part()
        body.ellipse(cx: 10, cy: Double(foot + 5 + bob), rx: 7.2, ry: 4.0) { x, y in
            y <= foot + 3 + bob ? .white : (y == foot + 8 + bob ? .stripe : .base)
        }
        g.stamp(body, outline: .full)
        hamsterHead(&g, 17, foot + 7 + bob, .open)
    }

    private static func drawHamsterBall(_ g: inout PixelGrid, _ f: Int) {
        let b = Double(f) * 0.4
        var body = Part()
        body.ellipse(cx: 12, cy: Double(foot + 4) + b, rx: 7.6, ry: 4.5 + b) { x, y in
            y <= foot + 1 ? .white : (y >= foot + 8 && x < 13 ? .stripe : .base)
        }
        g.stamp(body, outline: .full)
        hamsterHead(&g, 16, foot + 5, .closed)
    }

    private enum Paws { case down, chest, seed(Bool), face(Bool), kick(Int) }

    /// 坐直了：圆滚滚的身子，两只小手
    private static func drawHamsterSit(_ g: inout PixelGrid, nod: Int, eyes e: Eyes, paws: Paws) {
        var feet = Part()
        var kick = 0
        if case .kick(let k) = paws { kick = k % 2 == 0 ? 0 : 1 }
        feet.rect(9 - kick, foot, 11 - kick, foot, .nose)
        feet.rect(14 + kick, foot, 16 + kick, foot, .nose)
        g.stamp(feet, outline: .full)
        var body = Part()
        body.ellipse(cx: 12, cy: Double(foot + 5), rx: 6.2, ry: 5.0) { x, _ in x >= 12 ? .white : .base }
        g.stamp(body, outline: .full)
        let hx = 14, hy = foot + 12 - nod
        var cheeks = 0.0
        if case .seed(let bite) = paws, bite { cheeks = 0.6 }
        hamsterHead(&g, hx, hy, e, cheeks: cheeks)
        var hands = Part()
        switch paws {
        case .down:
            hands.rect(12, foot + 4, 13, foot + 4, .nose)
            hands.rect(17, foot + 4, 18, foot + 4, .nose)
        case .chest:
            hands.rect(13, foot + 5, 14, foot + 6, .nose)
            hands.rect(17, foot + 5, 18, foot + 6, .nose)
        case .seed(let bite):
            let y = foot + (bite ? 7 : 6)
            hands.rect(18, y, 19, y + 1, .stripe)       // 一颗瓜子
            hands.rect(16, y - 1, 17, y, .nose)
        case .face(let up):
            let y = foot + (up ? 10 : 8)
            hands.rect(17, y, 18, y + 1, .nose)
        case .kick(let k):
            hands.rect(12 - k % 2, foot + 5, 13 - k % 2, foot + 6, .nose)
            hands.rect(17 + k % 2, foot + 5, 18 + k % 2, foot + 6, .nose)
        }
        g.stamp(hands, outline: .full)
    }
}

// MARK: - 毛色和图片缓存

/// 小动物的毛色：每种四个，领养时先给家里没有的
enum CritterLook {
    static let count = 4

    /// (主色, 深一点, 最深的花纹, 肚皮)
    static func colors(_ kind: CritterKind, _ look: Int) -> (UInt32, UInt32, UInt32, UInt32) {
        let i = ((look % count) + count) % count
        switch kind {
        case .bird:
            return [(0x7CC84A, 0x5BA636, 0x3C7A2C, 0xF6E96B),       // 绿虎皮
                    (0x6FB7EE, 0x4C93D3, 0x2F68A6, 0xF4F8FF),       // 蓝虎皮
                    (0xFFD94F, 0xF0B934, 0xC98A1E, 0xFFF3B8),       // 金丝雀
                    (0xF59AAE, 0xDE7490, 0xA84D6B, 0xFFE9EC)][i]    // 粉团子
        case .hamster:
            return [(0xE9A857, 0xD08C3D, 0x9C6128, 0xFFF4E2),       // 金丝熊
                    (0xF4EDE4, 0xDCCFC0, 0xBBA893, 0xFFFFFF),       // 奶白
                    (0xA9A6B0, 0x8B8894, 0x5C5966, 0xF3F2F6),       // 灰三线
                    (0xB9805A, 0x9A6543, 0x6A432C, 0xF8E6D4)][i]    // 可可色
        }
    }

    static func name(_ kind: CritterKind, _ look: Int) -> String {
        let i = ((look % count) + count) % count
        switch kind {
        case .bird:
            return [L10n.tr("green", "绿色", "綠色"), L10n.tr("blue", "蓝色", "藍色"),
                    L10n.tr("yellow", "黄色", "黃色"), L10n.tr("pink", "粉色", "粉色")][i]
        case .hamster:
            return [L10n.tr("golden", "金色", "金色"), L10n.tr("cream", "奶白色", "奶白色"),
                    L10n.tr("gray", "灰色", "灰色"), L10n.tr("cocoa", "可可色", "可可色")][i]
        }
    }

    /// 商店里下一只给你看什么颜色：优先挑家里还没有的
    static func suggest(owned: [Int]) -> Int {
        let missing = (0..<count).filter { !owned.contains($0) }
        return missing.randomElement() ?? Int.random(in: 0..<count)
    }
}

final class CritterArtBook {
    let kind: CritterKind
    let palette: Palette
    private var cache: [CritterKey: (image: CGImage, box: GridBox)] = [:]

    init(kind: CritterKind, look: Int, base: Palette) {
        self.kind = kind
        let c = CritterLook.colors(kind, look)
        palette = base.with([
            (.base, RGB(hex: c.0)), (.shade, RGB(hex: c.1)), (.stripe, RGB(hex: c.2)), (.white, RGB(hex: c.3)),
            (.outline, RGB(hex: 0x3A2A2A)), (.eye, RGB(hex: 0x2B2228)), (.lid, RGB(hex: 0x3A2A2A)),
            (.nose, RGB(hex: 0xEE9AA4)), (.innerEar, RGB(hex: 0xF3A9AE)), (.tongue, RGB(hex: 0xD9536F)),
            (.blush, RGB(hex: 0xF7A6A0)), (.knob, RGB(hex: 0xF2963A)),
        ])
    }

    func sprite(_ key: CritterKey) -> (image: CGImage, box: GridBox) {
        if let s = cache[key] { return s }
        let g = CritterArtist.draw(key)
        let s = (g.makeImage(palette: palette), g.boundingBox ?? GridBox(minX: 0, minY: 0, maxX: 0, maxY: 0))
        cache[key] = s
        return s
    }

    func portrait() -> CGImage? {
        CritterArtist.draw(CritterKey(kind: kind)).makeCroppedImage(palette: palette)?.image
    }
}
