import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// MARK: - 品种的样子

extension SnakeSpecies {
    var displayName: String {
        switch self {
        case .cornSnake: return L10n.tr("Corn Snake", "玉米蛇", "玉米蛇")
        case .ballPython: return L10n.tr("Ball Python", "球蟒", "球蟒")
        case .milkSnake: return L10n.tr("Milk Snake", "奶蛇", "奶蛇")
        case .greenTree: return L10n.tr("Green Tree Python", "绿树蟒", "綠樹蟒")
        }
    }

    /// 这个品种的颜色：主色、花纹、花纹边、肚皮、浅色花纹、描边
    var colors: SnakeColors {
        switch self {
        case .cornSnake:
            return SnakeColors(main: 0xF4A259, mark: 0xE4563E, rim: 0xB8402F, belly: 0xFFF1DA, light: 0xF6D3A6, outline: 0x4A2A26)
        case .ballPython:
            return SnakeColors(main: 0xCFA66D, mark: 0x7A5134, rim: 0x55371F, belly: 0xFFF4DE, light: 0xE9CF9A, outline: 0x3A2620)
        case .milkSnake:
            return SnakeColors(main: 0xE5534B, mark: 0x3A3440, rim: 0x3A3440, belly: 0xFFF6EA, light: 0xFFF1D8, outline: 0x221B22)
        case .greenTree:
            return SnakeColors(main: 0x63C95B, mark: 0xF4FFF0, rim: 0x46A94A, belly: 0xF8E27A, light: 0x8EDC7C, outline: 0x22452A)
        }
    }
}

/// 一种蛇的几种颜色（0xRRGGBB）
struct SnakeColors {
    var main: UInt32        // 身体主色
    var mark: UInt32        // 花纹（玉米蛇的红斑、球蟒的棕斑、奶蛇的黑环、绿树蟒的白点）
    var rim: UInt32         // 花纹边上深一点的颜色
    var belly: UInt32       // 肚皮
    var light: UInt32       // 浅色的花纹（奶蛇的白环）
    var outline: UInt32     // 描边
}

// MARK: - 姿势

/// 蛇的姿势
enum SnakePose: Hashable, CaseIterable {
    case slither    // 爬：身体一拱一拱（12 帧，帧号 = 波浪走到哪了）
    case rest       // 趴着休息（2 帧，呼吸）
    case tongue     // 吐舌头（4 帧）
    case raise      // 抬起头左右摇（4 帧）
    case alert      // 抬头瞪大眼睛看（2 帧，舌头一进一出）
    case coil       // 盘成一团（2 帧，呼吸）
    case sleep      // 盘着睡觉（2 帧）
    case bask       // 伸得长长的晒太阳（2 帧，尾巴尖一翘一翘）
    case yawn       // 打哈欠（第 0 帧张一点，第 1 帧张大）
    case happy      // 被摸了：眯眼笑（2 帧，头一抬一抬）
    case eat        // 吃零食（第 0 帧叼着，第 1 帧咽下去）
    case dangle     // 被拎着：身体弯成 S 形扭来扭去（4 帧）
    case peek       // 从纸箱里探头（第 0 帧只露眼睛，第 1 帧露出整个头）
    case coilToy    // 盘在玩具上（2 帧）

    var frames: Int {
        switch self {
        case .slither: return SnakeArtist.wave
        case .tongue, .raise, .dangle: return 4
        default: return 2
        }
    }
}

/// 一帧蛇的"钥匙"：同一把钥匙永远画出同一张图
struct SnakeKey: Hashable {
    var pose: SnakePose
    var frame: Int = 0
    var facingLeft = false
}

/// 身体中线上的一个点（单位：格）
struct SnakeSpinePoint {
    var x: Double
    var y: Double
    var z: Double? = nil        // 前后顺序：大的盖在前面；nil = 按身体的顺序（越靠近头越在前面）
    var hidden = false          // 藏在玩具后面，不画
}

/// 眼睛的样子
enum SnakeEyes { case open, wide, happy, closed }
/// 嘴巴的样子
enum SnakeMouth { case smile, open, wide, treat }

/// 一帧蛇的形状：身体中线 + 头 + 表情（纯数据，测试可以直接检查）
struct SnakeShape {
    var spine: [SnakeSpinePoint] = []       // 从尾巴尖到脖子
    var head = (x: 0.0, y: 0.0)             // 头的中心
    var eyes = SnakeEyes.open
    var mouth = SnakeMouth.smile
    var tongue = 0                          // 0 不吐，1 吐一点，2 分叉的长舌头
    var thick = 2.3                         // 身体最粗处的半径
    var sameWidth = false                   // 整条一样粗（从纸箱里探头时只看得到脖子）
    var bellyDown = false                   // 肚皮永远朝下（盘起来的时候）
    var blush = true
}

// MARK: - 画蛇

/// 用代码画小蛇。坐标单位是像素格，原点在画布左下角，蛇默认朝右（头在右边）。
enum SnakeArtist {
    static let width = 60
    static let height = 40
    static let foot = 1                 // 肚皮贴着的那一行
    static let centerX = 30             // 蛇的"中心线"（正好在画布中间，左右翻转不会跳）
    static let wave = 12                // 爬的时候一个拱有多长（格）；爬的姿势正好 12 帧
    static let slitherX0 = 14           // 爬的时候尾巴尖在第几列
    static let headRX = 4.9, headRY = 4.4
    /// 被拎着时手抓在哪一格（在脖子上）
    static let dangleGrip = (x: 30, y: 30)

    // MARK: 身体粗细

    /// 身体某处的半径。t = 0 是尾巴尖，t = 1 是脖子
    static func radius(_ t: Double, thick: Double) -> Double {
        if t < 0.4 { return 0.7 + (thick - 0.7) * (t / 0.4) }
        if t > 0.9 { return thick - (t - 0.9) * 3 }
        return thick
    }

    /// 爬的时候用第几帧：让每个拱停在地面上同一个地方，身体从拱里"流过去"（真的蛇就是这样爬的）
    /// originCell：画布左边在屏幕上是第几格
    static func slitherFrame(originCell: Int, facingLeft: Bool) -> Int {
        let raw = facingLeft ? slitherX0 + 1 - width - originCell : originCell + slitherX0
        return ((raw % wave) + wave) % wave
    }

    // MARK: 形状

    /// 每个姿势的身体形状（纯函数，测试也用它）
    static func shape(for key: SnakeKey) -> SnakeShape {
        let f = key.frame
        switch key.pose {
        case .slither:
            return groundShape(amp: 4.2, offset: f)
        case .rest:
            return groundShape(amp: f % 2 == 0 ? 2.2 : 2.6, offset: 3)
        case .tongue:
            var s = groundShape(amp: 2.2, offset: 3)
            s.tongue = [0, 1, 2, 1][f % 4]
            return s
        case .raise:
            let sway: [Double] = [-1, 0, 1, 0]
            return raisedShape(height: 12, sway: sway[f % 4])
        case .alert:
            var s = raisedShape(height: 11, sway: 0)
            s.eyes = .wide
            s.tongue = f % 2 == 0 ? 0 : 2
            return s
        case .coil, .sleep:
            return coilShape(breath: f % 2 == 0 ? 0 : 0.35, sleeping: key.pose == .sleep)
        case .bask:
            return baskShape(tailUp: f % 2 == 1)
        case .yawn:
            var s = raisedShape(height: 9, sway: 0)
            s.eyes = .closed
            s.mouth = f % 2 == 0 ? .open : .wide
            return s
        case .happy:
            var s = raisedShape(height: f % 2 == 0 ? 4 : 5.5, sway: 0)
            s.eyes = .happy
            return s
        case .eat:
            var s = raisedShape(height: 4, sway: 0)
            s.mouth = f % 2 == 0 ? .treat : .smile
            s.eyes = f % 2 == 0 ? .open : .happy
            return s
        case .dangle:
            return dangleShape(phase: Double(f % 4) * .pi / 2)
        case .peek:
            return peekShape(up: f % 2 == 1)
        case .coilToy:
            return coilToyShape(breath: f % 2 == 0 ? 0 : 0.3)
        }
    }

    /// 趴在地上的身体：一拱一拱的波浪。offset = 波浪往后挪了几格
    static func groundShape(amp: Double, offset: Int) -> SnakeShape {
        let n = 30
        var s = SnakeShape()
        for i in 0..<n {
            let t = Double(i) / Double(n - 1)
            let v = Double(((i + offset) % wave + wave) % wave) / Double(wave)
            let c = max(0, cos(2 * .pi * v))
            let bump: Double = amp * sin(.pi * t) * pow(c, 1.5)        // 两头贴地，中间拱起来
            let y: Double = Double(foot) + radius(t, thick: s.thick) + bump
            s.spine.append(SnakeSpinePoint(x: Double(slitherX0 + i), y: y))
        }
        s.head = (x: Double(slitherX0 + n - 1) + 3.0, y: Double(foot) + headRY + 1.2)      // 下巴微微抬起来
        return s
    }

    /// 抬起头：后半截身体趴在地上，脖子弯弯地竖起来。height = 脖子顶端离地多高
    static func raisedShape(height: Double, sway: Double) -> SnakeShape {
        var s = SnakeShape()
        let groundN = 22
        let total = Double(groundN + 10)
        for i in 0..<groundN {
            let t = Double(i) / total
            let v = Double((i + 5) % wave) / Double(wave)
            let bump: Double = 1.4 * sin(.pi * t) * pow(max(0, cos(2 * .pi * v)), 1.5)
            s.spine.append(SnakeSpinePoint(x: Double(13 + i), y: Double(foot) + radius(t, thick: s.thick) + bump))
        }
        // 脖子：一条弯弯的曲线（二次贝塞尔曲线：起点、拉它的控制点、终点）
        let p0 = (x: 34.0, y: Double(foot) + s.thick)
        let p1 = (x: 42.0, y: Double(foot) + s.thick + 0.5)
        let p2 = (x: 39.0 + sway, y: Double(foot) + height)
        for k in 1...10 {
            let u = Double(k) / 10
            let a = (1 - u) * (1 - u), b = 2 * u * (1 - u), c = u * u
            s.spine.append(SnakeSpinePoint(x: a * p0.x + b * p1.x + c * p2.x, y: a * p0.y + b * p1.y + c * p2.y))
        }
        s.head = (x: p2.x + 2.4, y: p2.y + 2.2)
        return s
    }

    /// 伸得长长的晒太阳：身体平平地贴着地
    static func baskShape(tailUp: Bool) -> SnakeShape {
        let n = 34
        var s = SnakeShape()
        for i in 0..<n {
            let t = Double(i) / Double(n - 1)
            var y: Double = Double(foot) + radius(t, thick: s.thick)
            if tailUp && i < 4 { y += Double(4 - i) * 0.5 }
            s.spine.append(SnakeSpinePoint(x: Double(9 + i), y: y))
        }
        s.head = (x: Double(9 + n - 1) + 2.8, y: Double(foot) + headRY)
        s.eyes = .happy
        return s
    }

    /// 盘成一团：从下往上一圈一圈叠起来（从侧面看，像一卷绳子），头搁在最上面
    static func coilShape(breath: Double, sleeping: Bool) -> SnakeShape {
        var s = SnakeShape()
        s.bellyDown = true
        let turns = 1.75
        let steps = 90
        let thick = s.thick
        for i in 0...steps {
            let u = Double(i) / Double(steps)
            let theta: Double = .pi + u * turns * 2 * .pi
            let k: Double = u * turns                       // 第几圈（0 = 最下面一圈）
            let rx: Double = 8.6 - 2.2 * k + breath
            let ry: Double = 1.8 - 0.3 * k
            let r = radius(u * 0.92, thick: thick)
            // 第一圈平平地贴着地，转到后面才叠到上一层（不然最下面一圈会飘起来）
            let lift: Double = 3.1 * min(1, max(0, (k - 0.85) / 0.3))
            let cy: Double = Double(foot) + r + ry + lift
            // z：前面的半圈盖住后面的半圈，上面一圈盖住下面一圈
            s.spine.append(SnakeSpinePoint(x: 30 + rx * cos(theta), y: cy + ry * sin(theta), z: 3 * k - 2 * sin(theta)))
        }
        // 脖子从最上面一圈的后面伸出来，头搁在顶上
        let end = s.spine[s.spine.count - 1]
        let p0 = (x: end.x, y: end.y)
        let p1 = (x: end.x + 4, y: end.y + 1)
        let p2 = sleeping ? (x: end.x + 3.5, y: end.y + 1.2) : (x: end.x + 3, y: end.y + 3.4)
        for k in 1...6 {
            let w = Double(k) / 6
            let a = (1 - w) * (1 - w), b = 2 * w * (1 - w), c = w * w
            s.spine.append(SnakeSpinePoint(x: a * p0.x + b * p1.x + c * p2.x, y: a * p0.y + b * p1.y + c * p2.y,
                                           z: 20 + Double(k)))
        }
        s.head = sleeping ? (x: p2.x + 2.6, y: p2.y + 1.6) : (x: p2.x + 2.4, y: p2.y + 2.4)
        if sleeping { s.eyes = .closed }
        return s
    }

    /// 盘在玩具上：尾巴从左边绕到玩具后面（看不见），再从前面绕回来，最后抬起头
    static func coilToyShape(breath: Double) -> SnakeShape {
        var s = SnakeShape()
        s.bellyDown = true
        let rx: Double = 9 + breath, ry: Double = 1.6
        let cy: Double = Double(foot) + s.thick + ry
        // 尾巴：平平地躺在左边
        for i in 0..<12 {
            let t = Double(i) / 40
            s.spine.append(SnakeSpinePoint(x: Double(8 + i), y: Double(foot) + radius(t, thick: s.thick)))
        }
        // 绕一圈：先在玩具后面（藏起来），再到前面
        for i in 0...40 {
            let u = Double(i) / 40
            let theta: Double = .pi - u * 2 * .pi           // 从左边出发，经过后面到右边，再经过前面回到左边
            let back = sin(theta) > 0.05
            s.spine.append(SnakeSpinePoint(x: 30 + rx * cos(theta), y: cy + ry * sin(theta), hidden: back))
        }
        // 脖子从左前方抬起来，看着玩具
        let start = s.spine[s.spine.count - 1]
        let p1 = (x: start.x - 2.5, y: start.y + 3)
        let p2 = (x: start.x + 1.5, y: Double(foot) + 8.5)
        for k in 1...8 {
            let w = Double(k) / 8
            let a = (1 - w) * (1 - w), b = 2 * w * (1 - w), c = w * w
            s.spine.append(SnakeSpinePoint(x: a * start.x + b * p1.x + c * p2.x, y: a * start.y + b * p1.y + c * p2.y))
        }
        s.head = (x: p2.x + 2.4, y: p2.y + 2.2)
        s.eyes = .happy
        return s
    }

    /// 被拎着：手抓着脖子，身体垂下来弯成 S 形，phase 让它扭来扭去
    static func dangleShape(phase: Double) -> SnakeShape {
        var s = SnakeShape()
        let n = 30
        let gx = Double(dangleGrip.x), gy = Double(dangleGrip.y)
        var pts: [SnakeSpinePoint] = []
        for i in 0..<n {
            let d = Double(i)
            let amp: Double = 3.4 * min(1, d / 7)
            let x: Double = gx + amp * sin(2 * .pi * d / 13 + phase)
            pts.append(SnakeSpinePoint(x: x, y: gy - d * 0.9))
        }
        s.spine = pts.reversed()                    // 从尾巴尖（最下面）到脖子（手抓的地方）
        s.head = (x: gx + 2.4, y: gy + 2.6)
        s.eyes = .wide
        return s
    }

    /// 从纸箱里探头：只画脖子和头（下面被纸箱前面挡住）
    static func peekShape(up: Bool) -> SnakeShape {
        var s = SnakeShape()
        s.sameWidth = true
        let hy: Double = Double(foot) + (up ? 11.5 : 8.8)
        for i in 0..<7 {
            let w = Double(i) / 6
            s.spine.append(SnakeSpinePoint(x: 30 + w * 0.5, y: Double(foot) + 2 + w * (hy - 4.5 - Double(foot))))
        }
        s.head = (x: 31, y: hy)
        return s
    }

    /// 蜕下来的皮：扁扁的、淡淡的一条（没有头）
    static func skinShape() -> SnakeShape {
        var s = SnakeShape()
        s.thick = 1.3
        s.blush = false
        for i in 0..<24 {
            let t = Double(i) / 23
            let wob: Double = 0.6 * sin(Double(i) * 0.9)
            s.spine.append(SnakeSpinePoint(x: Double(2 + i), y: Double(foot) + radius(t, thick: s.thick) + max(0, wob)))
        }
        s.head = (x: -100, y: -100)                 // 没有头
        return s
    }

    // MARK: 上色

    /// 身体上某一格用什么颜料。s = 离尾巴尖多远（格），side = 1 在背上，-1 在肚皮上
    static func bodyInk(_ species: SnakeSpecies, s: Double, side: Double) -> Ink {
        if side < -0.42 { return .white }               // 肚皮
        if s < 1.5 { return .base }                     // 尾巴尖不画花纹
        let back = side > -0.1
        switch species {
        case .cornSnake:                                // 背上一块一块的红色鞍斑，边上深一点
            let p = s.truncatingRemainder(dividingBy: 7)
            guard back, p >= 1, p < 3.8 else { return .base }
            return (p < 1.5 || p >= 3.3) ? .shade : .stripe
        case .ballPython:                               // 大块的棕色斑，中间浅一点
            let p = s.truncatingRemainder(dividingBy: 8)
            guard back, p >= 0.5, p < 4.2 else { return .base }
            if p < 1.1 || p >= 3.6 { return .shade }
            return side > 0.55 && p >= 2 && p < 2.8 ? .whiteShade : .stripe
        case .milkSnake:                                // 红、黑、白、黑一圈一圈
            let p = s.truncatingRemainder(dividingBy: 8)
            if p < 4 { return .base }
            if p < 5 || p >= 7 { return .stripe }
            return .whiteShade
        case .greenTree:                                // 绿色，背上一颗一颗小白点
            let p = s.truncatingRemainder(dividingBy: 6)
            if side > 0.5 && p >= 2 && p < 3.1 { return .stripe }
            if side > 0.75 { return .shade }
            return .base
        }
    }

    /// 一格画了什么（颜料、在身体上的位置、前后顺序）
    private struct Cell {
        var ink: Ink
        var s: Double
        var z: Double
    }

    /// 沿着中线一小段一小段地取点（每个点是一个圆片）
    private struct Sample {
        var x: Double, y: Double, s: Double, z: Double, r: Double
        var nx: Double, ny: Double          // 肚皮朝哪边
        var hidden: Bool
        var order: Int
    }

    private static func samples(_ shape: SnakeShape) -> (list: [Sample], total: Double) {
        let pts = shape.spine
        guard pts.count >= 2 else { return ([], 0) }
        var lengths: [Double] = [0]
        for i in 1..<pts.count {
            lengths.append(lengths[i - 1] + hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y))
        }
        let total = max(lengths[lengths.count - 1], 0.001)
        var list: [Sample] = []
        for i in 0..<(pts.count - 1) {
            let a = pts[i], b = pts[i + 1]
            let len = max(hypot(b.x - a.x, b.y - a.y), 0.0001)
            let steps = max(1, Int((len / 0.35).rounded(.up)))
            let tx = (b.x - a.x) / len, ty = (b.y - a.y) / len
            let last = i == pts.count - 2
            for k in 0...(last ? steps : steps - 1) {
                let f = Double(k) / Double(steps)
                let sAt = lengths[i] + len * f
                let r = shape.sameWidth ? shape.thick : radius(sAt / total, thick: shape.thick)
                var z = sAt
                if let za = a.z { z = za + ((b.z ?? za) - za) * f }
                list.append(Sample(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f, s: sAt, z: z, r: r,
                                   nx: ty, ny: -tx, hidden: a.hidden && (b.hidden || f < 0.5), order: list.count))
            }
        }
        return (list, total)
    }

    /// 画一帧
    static func draw(_ key: SnakeKey, species: SnakeSpecies) -> PixelGrid {
        var g = paint(shape(for: key), species: species)
        if key.facingLeft { g.flipHorizontally() }
        return g
    }

    /// 蜕下来的皮（单独一张小图）
    static func skin() -> PixelGrid {
        paint(skinShape(), species: .cornSnake, width: 28, height: 7, ghost: true)
    }

    /// 把形状涂成像素：先画身体（按前后顺序），再画头，再描边，最后画脸
    static func paint(_ shape: SnakeShape, species: SnakeSpecies, width w: Int = width, height h: Int = height,
                      ghost: Bool = false) -> PixelGrid {
        var cells: [Int: Cell] = [:]
        func key(_ x: Int, _ y: Int) -> Int { y * w + x }
        let (raw, total) = samples(shape)
        let sorted = raw.sorted { $0.z == $1.z ? $0.order < $1.order : $0.z < $1.z }
        for p in sorted where !p.hidden {
            let y0 = Int((p.y - p.r).rounded(.down)), y1 = Int((p.y + p.r).rounded(.up))
            let x0 = Int((p.x - p.r).rounded(.down)), x1 = Int((p.x + p.r).rounded(.up))
            for y in y0...y1 {
                for x in x0...x1 where x >= 0 && y >= 0 && x < w && y < h {
                    let dx = Double(x) - p.x, dy = Double(y) - p.y
                    if dx * dx + dy * dy > p.r * p.r + 0.3 { continue }
                    let side: Double
                    if shape.bellyDown {
                        side = dy / max(p.r, 0.5) * 0.75          // 盘起来时肚皮露得少一点
                    } else {
                        side = -(dx * p.nx + dy * p.ny) / max(p.r, 0.5)
                    }
                    let ink: Ink = ghost ? ghostInk(s: p.s, side: side) : bodyInk(species, s: p.s, side: side)
                    cells[key(x, y)] = Cell(ink: ink, s: p.s, z: p.z)
                }
            }
        }
        // 头：一个圆圆的大脑袋，下巴是肚皮的颜色
        let hx = shape.head.x, hy = shape.head.y
        if hx > -50 {
            let hz: Double = 1_000_000
            for y in Int(hy - headRY - 1)...Int(hy + headRY + 1) {
                for x in Int(hx - headRX - 1)...Int(hx + headRX + 1) where x >= 0 && y >= 0 && x < w && y < h {
                    let dx = (Double(x) - hx) / headRX, dy = (Double(y) - hy) / headRY
                    if dx * dx + dy * dy > 1.0 { continue }
                    cells[key(x, y)] = Cell(ink: headInk(species, x: Double(x) - hx, y: Double(y) - hy), s: total + 2, z: hz)
                }
            }
        }
        // 描边：外面一圈，加上"前面一段身体压在后面一段上"的地方
        var g = PixelGrid(width: w, height: h)
        let gap: Double = shape.thick * 2 + 3
        var lines: [(Int, Int)] = []
        for (k, c) in cells {
            let x = k % w, y = k / w
            g[x, y] = c.ink
            for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                let nx = x + dx, ny = y + dy
                guard nx >= 0, ny >= 0, nx < w, ny < h else { continue }
                if let n = cells[key(nx, ny)] {
                    if abs(n.s - c.s) > gap && n.z > c.z { lines.append((x, y)) }
                } else {
                    lines.append((nx, ny))
                }
            }
        }
        for (x, y) in lines { g[x, y] = .outline }
        if hx > -50 { drawFace(&g, shape) }
        return g
    }

    /// 蜕下来的皮：淡淡的颜色，隐隐约约有花纹
    private static func ghostInk(s: Double, side: Double) -> Ink {
        if side < -0.4 { return .white }
        let p = s.truncatingRemainder(dividingBy: 5)
        return p >= 2 && p < 3.2 ? .stripe : .base
    }

    /// 头上的颜色：下巴浅色；奶蛇后脑勺有一圈黑，球蟒头顶深一点，玉米蛇额头一小块红
    private static func headInk(_ species: SnakeSpecies, x: Double, y: Double) -> Ink {
        if y < -1.4 && x > -2.2 { return .white }
        switch species {
        case .milkSnake:
            if x < -2.6 { return .stripe }
        case .ballPython:
            if y > 2.2 && x < 1.5 { return .stripe }
        case .cornSnake:
            if y > 2.4 && x > -2.5 && x < 0.5 { return .stripe }
        case .greenTree:
            if y > 2.6 && x > -1 && x < 0 { return .stripe }
        }
        return .base
    }

    /// 眼睛、腮红、小嘴巴、舌头。直接点在画布上（不再描边）
    private static func drawFace(_ g: inout PixelGrid, _ s: SnakeShape) {
        let ix = Int(s.head.x.rounded()), iy = Int(s.head.y.rounded())
        let ex = ix + 1, ey = iy
        // 眼睛
        switch s.eyes {
        case .open:
            for (dx, dy) in [(0, 0), (1, 0), (0, 1), (1, 1), (0, 2), (1, 2)] { g[ex + dx, ey + dy] = .eye }
            g[ex, ey + 2] = .bubbleShine
        case .wide:
            for (dx, dy) in [(0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1), (0, 2), (1, 2), (2, 2)] { g[ex - 1 + dx, ey + dy] = .eye }
            g[ex - 1, ey + 2] = .bubbleShine
            g[ex + 1, ey] = .bubbleShine
        case .happy:                                    // ^ 笑眯眯
            g[ex - 1, ey + 1] = .outline
            g[ex, ey + 2] = .outline
            g[ex + 1, ey + 2] = .outline
            g[ex + 2, ey + 1] = .outline
        case .closed:                                   // ‿ 睡着了
            g[ex - 1, ey + 1] = .outline
            g[ex, ey] = .outline
            g[ex + 1, ey] = .outline
            g[ex + 2, ey + 1] = .outline
        }
        // 腮红
        if s.blush {
            g[ex - 2, ey - 1] = .blush
            g[ex - 1, ey - 1] = .blush
        }
        // 嘴巴（在眼睛前下方，下巴浅色的地方）
        switch s.mouth {
        case .smile:                                    // 小小的 u 形微笑
            g[ix + 2, iy - 2] = .outline
            g[ix + 3, iy - 3] = .outline
            g[ix + 4, iy - 2] = .outline
        case .treat:                                    // 嘴里叼着一块粉色小零食
            g[ix + 2, iy - 2] = .outline
            g[ix + 3, iy - 3] = .outline
            for (dx, dy) in [(4, -2), (5, -2), (4, -3), (5, -3)] { g[ix + dx, iy + dy] = .pink }
            for (dx, dy) in [(4, -1), (5, -1), (6, -2), (6, -3), (4, -4), (5, -4)] { g[ix + dx, iy + dy] = .outline }
        case .open, .wide:                              // 打哈欠：张开小嘴，里面是粉色的
            let deep = s.mouth == .wide ? 1 : 0
            let top = iy - 1, bottom = iy - 3 - deep
            for x in (ix + 1)...(ix + 4) {
                g[x, top] = .outline
                g[x, bottom] = .outline
            }
            for y in (bottom + 1)...(top - 1) {
                g[ix + 1, y] = .outline
                let inside: Ink = y == bottom + 1 ? .tongue : .eye      // 下面是粉色小舌头，上面黑黑的
                for x in (ix + 2)...(ix + 4) { g[x, y] = inside }
                g[ix + 5, y] = .outline
            }
            g[ix + 5, top] = .outline
            g[ix + 5, bottom] = .outline
        }
        // 舌头：从嘴前面伸出来
        let tx = ix + 5, ty = iy - 2
        if s.tongue >= 1 {
            g[tx, ty] = .tongue
            g[tx + 1, ty] = .tongue
        }
        if s.tongue >= 2 {
            g[tx + 2, ty] = .tongue
            g[tx + 3, ty + 1] = .tongue
            g[tx + 3, ty - 1] = .tongue
        }
    }
}

// MARK: - 图片缓存

/// 一条蛇的图片缓存（每个品种颜色不一样，所以每条蛇一本）
final class SnakeArtBook {
    let species: SnakeSpecies
    let palette: Palette
    private var cache: [SnakeKey: (image: CGImage, box: GridBox)] = [:]
    private var skinImage: CGImage?

    init(species: SnakeSpecies, base: Palette) {
        self.species = species
        palette = Self.palette(species, base: base)
    }

    /// 在玩具调色板的基础上换成这个品种的颜色
    static func palette(_ species: SnakeSpecies, base: Palette) -> Palette {
        let c = species.colors
        return base.with([
            (.base, RGB(hex: c.main)), (.stripe, RGB(hex: c.mark)), (.shade, RGB(hex: c.rim)),
            (.white, RGB(hex: c.belly)), (.whiteShade, RGB(hex: c.light)), (.outline, RGB(hex: c.outline)),
            (.eye, RGB(hex: 0x241C22)), (.blush, RGB(hex: 0xF7A0B4)), (.tongue, RGB(hex: 0xF0617F)),
        ])
    }

    /// 蜕下来的皮用的淡色调色板
    static func skinPalette(base: Palette) -> Palette {
        base.with([(.base, RGB(hex: 0xF1E9DA)), (.stripe, RGB(hex: 0xE0D3BD)), (.white, RGB(hex: 0xF8F3EA)),
                   (.outline, RGB(hex: 0xC2B39C))])
    }

    func sprite(_ key: SnakeKey) -> (image: CGImage, box: GridBox) {
        if let s = cache[key] { return s }
        let g = SnakeArtist.draw(key, species: species)
        let s = (g.makeImage(palette: palette), g.boundingBox ?? GridBox(minX: 0, minY: 0, maxX: 0, maxY: 0))
        cache[key] = s
        return s
    }

    /// 盘起来的样子，裁掉空白（商店图标、面板头像）
    func portrait() -> CGImage? {
        SnakeArtist.draw(SnakeKey(pose: .coil), species: species).makeCroppedImage(palette: palette)?.image
    }

    /// 蜕下来的皮
    func skin() -> CGImage {
        if let s = skinImage { return s }
        let img = SnakeArtist.skin().makeImage(palette: Self.skinPalette(base: palette))
        skinImage = img
        return img
    }
}
