import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// MARK: - 品种和毛色

/// 小狗的品种。领养时随机给一只，每个品种有几种毛色
enum DogBreed: String, Codable, CaseIterable {
    case pomeranian, shiba, husky, corgi, bichon, dachshund

    var displayName: String {
        switch self {
        case .pomeranian: return L10n.tr("Pomeranian", "博美", "博美")
        case .shiba: return L10n.tr("Shiba Inu", "柴犬", "柴犬")
        case .husky: return L10n.tr("Husky", "哈士奇", "哈士奇")
        case .corgi: return L10n.tr("Corgi", "柯基", "柯基")
        case .bichon: return L10n.tr("Bichon", "比熊", "比熊")
        case .dachshund: return L10n.tr("Dachshund", "腊肠", "臘腸")
        }
    }

    /// 体型：腿多长、身子多长、什么耳朵、什么尾巴、身上什么花纹
    var build: DogBuild {
        switch self {
        case .pomeranian: return DogBuild(legs: 3, extra: 0, ears: .small, tail: .curl, marks: .none, snout: 0, fluffy: true)
        case .shiba: return DogBuild(legs: 3, extra: 1, ears: .big, tail: .curl, marks: .bib, snout: 1, fluffy: false)
        case .husky: return DogBuild(legs: 4, extra: 2, ears: .big, tail: .plume, marks: .mask, snout: 1, fluffy: false)
        case .corgi: return DogBuild(legs: 2, extra: 2, ears: .big, tail: .stub, marks: .bib, snout: 1, fluffy: false)
        case .bichon: return DogBuild(legs: 3, extra: 0, ears: .floppy, tail: .curl, marks: .none, snout: 0, fluffy: true)
        case .dachshund: return DogBuild(legs: 2, extra: 4, ears: .floppy, tail: .thin, marks: .none, snout: 1, fluffy: false)
        }
    }

    /// 这个品种有哪几种毛色：(名字, 主色, 暗面, 花纹色)
    var colors: [(name: String, main: UInt32, shade: UInt32, mark: UInt32)] {
        switch self {
        case .pomeranian: return [
            (L10n.tr("White", "白色", "白色"), 0xFFFBF3, 0xEADCC6, 0xFFFBF3),
            (L10n.tr("Cream", "奶油色", "奶油色"), 0xF7E2BC, 0xDDBF8E, 0xFFF6E6),
            (L10n.tr("Orange", "橘色", "橘色"), 0xF0A860, 0xC98340, 0xFBD9A8)]
        case .shiba: return [
            (L10n.tr("Red", "赤色", "赤色"), 0xE39A52, 0xBC7535, 0xFFF4E2),
            (L10n.tr("Black & Tan", "黑色", "黑色"), 0x3B3236, 0x28212A, 0xF6E9D6),
            (L10n.tr("Sesame", "芝麻色", "芝麻色"), 0xB98A5E, 0x8E6544, 0xFFF4E2)]
        case .husky: return [
            (L10n.tr("Gray", "灰白", "灰白"), 0x8E949E, 0x6D737E, 0xFFFFFF),
            (L10n.tr("Black", "黑白", "黑白"), 0x48474F, 0x302F37, 0xFFFFFF),
            (L10n.tr("Red", "红白", "紅白"), 0xC5835A, 0x9E6440, 0xFFFFFF)]
        case .corgi: return [
            (L10n.tr("Red", "黄白", "黃白"), 0xEBA35C, 0xC27E3B, 0xFFF6E8),
            (L10n.tr("Sable", "深棕", "深棕"), 0xB27443, 0x8A5530, 0xFFF6E8)]
        case .bichon: return [
            (L10n.tr("White", "白色", "白色"), 0xFFFDF8, 0xE8E0D4, 0xFFFDF8)]
        case .dachshund: return [
            (L10n.tr("Red", "红棕", "紅棕"), 0xC8743E, 0xA0582B, 0xE6A26C),
            (L10n.tr("Chocolate", "巧克力", "巧克力"), 0x7A4A2E, 0x5C3420, 0xD9A070),
            (L10n.tr("Black & Tan", "黑棕", "黑棕"), 0x35302F, 0x221E1E, 0xC98A4E)]
        }
    }
}

/// 体型参数（画狗时用）
struct DogBuild {
    enum Ears { case small, big, floppy }       // 小尖耳 / 大立耳 / 垂耳
    enum Tail { case curl, plume, stub, thin }  // 卷在背上 / 竖起来的大毛尾巴 / 几乎没有 / 细长
    enum Marks { case none, bib, mask }         // 纯色 / 嘴边胸口白（柴犬、柯基）/ 脸下半截白（哈士奇）
    var legs: Int                               // 腿有几格高
    var extra: Int                              // 身子比博美长几格（腊肠最长）
    var ears: Ears
    var tail: Tail
    var marks: Marks
    var snout: Int                              // 嘴长出来几格
    var fluffy: Bool                            // 毛蓬蓬的（身体更圆）
}

/// 一只狗长什么样：品种 + 第几种毛色。存进存档
struct DogLook: Codable, Hashable {
    var breed: DogBreed
    var color: Int

    static func random() -> DogLook {
        let b = DogBreed.allCases.randomElement()!
        return DogLook(breed: b, color: Int.random(in: 0..<b.colors.count))
    }

    private var swatch: (name: String, main: UInt32, shade: UInt32, mark: UInt32) {
        let all = breed.colors
        return all[min(max(color, 0), all.count - 1)]
    }

    /// 给人看的描述，比如"柴犬 · 赤色"
    var summary: String { "\(breed.displayName) · \(swatch.name)" }

    /// 这只狗的调色板：在玩具调色板的基础上换掉毛色
    func palette(base: Palette) -> Palette {
        let s = swatch
        let main = RGB(hex: s.main)
        let dark = main.luminance < 0.35
        return base.with([
            (.fur, main), (.furShade, RGB(hex: s.shade)), (.furCream, RGB(hex: s.mark)),
            (.outline, dark ? RGB(hex: 0x15121A) : RGB(hex: 0x2B2228)),
            (.eye, dark ? RGB(hex: 0xD9A35E) : RGB(hex: 0x241C22)),       // 黑狗的眼睛用琥珀色，才看得见
            (.innerEar, dark ? RGB(hex: 0x9C6F62) : RGB(hex: 0xF2B8B8)),
        ])
    }
}

// MARK: - 姿势

/// 小狗的姿势
enum DogPose: Hashable, CaseIterable {
    case stand
    case walk       // 走路（4 帧）
    case run        // 小跑（4 帧，腿迈得更开）
    case sit        // 坐着吐舌头
    case lie        // 趴着
    case sleep      // 趴着睡觉
    case sniff      // 低头闻
    case hop        // 开心地蹦起来
    case bark       // 汪！
    case leash      // 坐着、嘴里叼着牵引绳（想出门）
    case carry      // 嘴里叼着球
    case playBow    // 玩耍鞠躬（前趴屁股翘，尾巴狂摇）
    case bellyUp    // 翻肚皮求摸
    case headTilt   // 坐着歪头好奇
    case stretch    // 伸懒腰
    case spin       // 开心转圈小跳
    case dig        // 前爪刨地
    case trickPaw   // 坐着伸出前爪握手
    case cuddle     // 卷起来依偎打盹
}

/// 一帧小狗的"钥匙"，和猫的 SpriteKey 一个思路：同一把钥匙永远画出同一张图
struct DogKey: Hashable {
    var pose: DogPose
    var frame: Int = 0
    var facingLeft = false
}

// MARK: - 画狗

/// 用代码一笔一笔画小狗。所有品种共用一副身体，按 DogBuild 拉长、缩短、换耳朵尾巴。
/// 坐标单位是像素格，原点在画布左下角，小狗默认朝右。
enum DogArtist {
    static let width = 38
    static let height = 28
    static let foot = 1                 // 脚底所在的行
    static let centerX = 17             // 小狗的"中心线"（窗口按这个对准位置）
    private static let shift = 2        // 整只狗往右挪 2 格，给尾巴留地方

    /// 身体姿态
    private enum Body { case stand, sit, lie, playBow, bellyUp, cuddle }

    /// 画一帧需要的全部参数
    private struct Look {
        var body: Body = .stand
        var legPhase = 0                // 走路的第几帧（0 = 站好）
        var stride = 1                  // 腿迈多大（小跑时 2）
        var lift = 0                    // 整只狗离地多高（蹦起来）
        var headDX = 0, headDY = 0      // 头往前 / 往下挪多少（闻地面时低头）
        var tailWag = 0                 // 尾巴往哪边摆（-1 / 0 / 1）
        var eyesClosed = false
        var tongue = true               // 吐舌头
        var mouthOpen = false           // 张嘴叫
        var leash = false               // 嘴里叼着绳子
        var ball = false                // 嘴里叼着球
        var breath = 0                  // 睡觉时肚子一起一伏
        var raisePaw = false            // 握手举起前爪
        var digFrame = 0                // 刨地动画帧
        var headTilt = 0                // 歪头方向（-1 / 0 / 1）
    }

    private static func look(for key: DogKey) -> Look {
        var look = Look()
        let f = key.frame
        switch key.pose {
        case .stand:
            look.tailWag = f % 2 == 0 ? 0 : 1
        case .walk:
            look.legPhase = f % 4
            look.tailWag = (f / 2) % 2 == 0 ? -1 : 1
        case .run:
            look.legPhase = f % 4
            look.stride = 2
            look.tailWag = f % 2 == 0 ? -1 : 1
            look.lift = f % 2
        case .sit:
            look.body = .sit
            look.tailWag = f % 2 == 0 ? -1 : 1
        case .lie:
            look.body = .lie
            look.tongue = false
            look.tailWag = f % 2
        case .sleep:
            look.body = .lie
            look.eyesClosed = true
            look.tongue = false
            look.headDY = -1
            look.breath = f % 2
        case .sniff:
            look.headDX = 1
            look.headDY = -4 - f % 2
            look.tongue = false
            look.tailWag = f % 2 == 0 ? -1 : 1
        case .hop:
            look.lift = f % 2 == 0 ? 3 : 1
            look.legPhase = 1
            look.stride = 2
            look.tailWag = f % 2 == 0 ? -1 : 1
        case .bark:
            look.mouthOpen = f % 2 == 1
            look.tongue = f % 2 == 0
            look.headDY = f % 2
        case .leash:
            look.body = .sit
            look.tongue = false
            look.leash = true
            look.tailWag = f % 2 == 0 ? -1 : 1
        case .carry:
            look.tongue = false
            look.ball = true
            look.legPhase = f % 4
            look.tailWag = f % 2 == 0 ? -1 : 1
        case .playBow:
            look.body = .playBow
            look.tailWag = f % 2 == 0 ? -1 : 1
            look.tongue = true
            look.headDY = f % 2 == 0 ? 0 : -1
        case .bellyUp:
            look.body = .bellyUp
            look.eyesClosed = true
            look.tongue = true
            look.tailWag = f % 2 == 0 ? -1 : 1
            look.breath = f % 2
        case .headTilt:
            look.body = .sit
            look.tongue = false
            look.headTilt = f % 2 == 0 ? 1 : -1
            look.headDY = f % 2
            look.tailWag = f % 2 == 0 ? 0 : 1
        case .stretch:
            look.body = .playBow
            look.eyesClosed = true
            look.tongue = false
            look.headDX = 1
            look.headDY = -1
            look.tailWag = f % 2
        case .spin:
            look.lift = f % 2 == 0 ? 2 : 1
            look.legPhase = f % 4
            look.stride = 2
            look.tailWag = f % 2 == 0 ? -1 : 1
        case .dig:
            look.headDX = 1
            look.headDY = -3 - (f % 2)
            look.digFrame = (f % 2) + 1
            look.tongue = true
            look.tailWag = f % 2 == 0 ? -1 : 1
        case .trickPaw:
            look.body = .sit
            look.raisePaw = true
            look.tongue = true
            look.tailWag = f % 2 == 0 ? -1 : 1
        case .cuddle:
            look.body = .cuddle
            look.eyesClosed = true
            look.tongue = false
            look.breath = f % 2
            look.tailWag = 0
        }
        return look
    }

    static func draw(_ key: DogKey, breed: DogBreed) -> PixelGrid {
        var g = PixelGrid(width: width, height: height)
        let mouth = paint(&g, look(for: key), breed.build)
        g.anchor = mouth
        if key.facingLeft { g.flipHorizontally() }
        return g
    }

    /// 画完返回嘴的位置（叼东西、连牵引绳用）
    private static func paint(_ g: inout PixelGrid, _ k: Look, _ b: DogBuild) -> (x: Int, y: Int) {
        let s = Double(shift), e = Double(b.extra)
        let y0 = foot + k.lift
        let L = b.legs
        let base = y0 + L                           // 身体下沿
        let fat = b.fluffy ? 0.5 : 0.0
        var back = Part()       // 远处的腿和尾巴（先画，被身体挡住）
        var body = Part()
        var head = Part()
        let hx: Double, hy: Double                  // 头的中心

        switch k.body {
        case .stand:
            // 腿：远处两条颜色暗一点；刨地时前爪交替抬起往前刨
            let legs = legOffsets(phase: k.legPhase, stride: k.stride)
            for (i, baseX) in [shift + 8, shift + 17 + b.extra].enumerated() {
                let far = legs[i * 2], near = legs[i * 2 + 1]
                if i == 1 && k.digFrame > 0 {
                    let digLift = k.digFrame == 1 ? 2 : 0
                    let digOut = k.digFrame == 1 ? 2 : 1
                    back.rect(baseX - 2 + (2 - digOut), y0 + (2 - digLift), baseX - 1 + (2 - digOut), base, .furShade)
                    body.rect(baseX + digOut, y0 + digLift, baseX + 1 + digOut, base, .fur)
                } else {
                    back.rect(baseX - 2 + far.dx, y0 + far.dy, baseX - 1 + far.dx, base, .furShade)
                    body.rect(baseX + near.dx, y0 + near.dy, baseX + 1 + near.dx, base, .fur)
                }
            }
            body.ellipse(cx: s + 12.5 + e / 2, cy: Double(base) + 4.5, rx: 7 + fat + e / 2, ry: 4.1 + fat, ink: { _, _ in .fur })
            body.ellipse(cx: s + 18.5 + e, cy: Double(base) + 5.5, rx: 3.7 + fat, ry: 4.3 + fat, ink: { _, _ in .fur })
            body.rect(shift + 8, base, shift + 16 + b.extra, base + 1, .fur)
            tail(&back, b, x: s + 6.5, y: Double(base) + 8, wag: k.tailWag)
            hx = s + 21.5 + e + Double(k.headDX)
            hy = Double(base) + 11 + Double(k.headDY)
        case .sit:
            // 后腿收在屁股下面，前腿直直撑着（握手时近处前爪抬起伸向前方）
            let up = Double(L - 3)
            body.ellipse(cx: s + 12 + e / 3, cy: Double(y0) + 5, rx: 6 + fat, ry: 4.4 + fat, ink: { _, _ in .fur })         // 屁股
            body.ellipse(cx: s + 15.5 + e / 2, cy: Double(y0) + 9.5 + up, rx: 5 + fat, ry: 5.3 + fat, ink: { _, _ in .fur }) // 竖起来的身体
            body.ellipse(cx: s + 18.5 + e / 2, cy: Double(y0) + 10 + up, rx: 3.4 + fat, ry: 4.4 + fat, ink: { _, _ in .fur }) // 胸口
            let fx = shift + 18 + b.extra / 2
            back.rect(fx - 3, y0, fx - 2, y0 + 6 + L - 3, .furShade)                     // 远处的前腿
            if k.raisePaw {
                body.rect(fx + 1, y0 + 5, fx + 5, y0 + 6, .fur)                          // 抬起的小爪子
            } else {
                body.rect(fx, y0, fx + 1, y0 + 6 + L - 3, .fur)                          // 近处的前腿
            }
            body.rect(shift + 8, y0, shift + 11, y0 + 1, .fur)                           // 后脚
            tail(&back, b, x: s + 5.5, y: Double(y0) + 5, wag: k.tailWag)
            hx = s + 20 + e / 2 + Double(k.headDX)
            hy = Double(y0) + 16 + up + Double(k.headDY)
        case .lie:
            // 整只狗摊在地上，前爪伸到前面
            let br = Double(k.breath) * 0.4
            body.ellipse(cx: s + 14 + e / 2, cy: Double(y0) + 4 + br, rx: 7 + fat + e / 2, ry: 3.6 + fat + br, ink: { _, _ in .fur })
            body.ellipse(cx: s + 19.5 + e, cy: Double(y0) + 4.5, rx: 3.5 + fat, ry: 3.8 + fat, ink: { _, _ in .fur })
            body.rect(shift + 20 + b.extra, y0, shift + 25 + b.extra, y0 + 1, .fur)       // 前爪
            tail(&back, b, x: s + 7 - (b.tail == .thin ? 1 : 0), y: Double(y0) + 3.5, wag: k.tailWag)
            hx = s + 22.5 + e + Double(k.headDX)
            hy = Double(y0) + 7.5 + Double(k.headDY)
        case .playBow:
            // 玩耍鞠躬 / 伸懒腰：后腿站直屁股翘高，胸口压低贴地，前爪往前伸
            back.rect(shift + 6, y0, shift + 7, base + 1, .furShade)
            body.rect(shift + 8, y0, shift + 9, base + 1, .fur)
            body.ellipse(cx: s + 10.5, cy: Double(base) + 5.5, rx: 5.2 + fat, ry: 4.0 + fat, ink: { _, _ in .fur })
            body.ellipse(cx: s + 16.5 + e / 2, cy: Double(y0) + 4.0, rx: 5.5 + fat + e / 2, ry: 3.2 + fat, ink: { _, _ in .fur })
            body.rect(shift + 19 + b.extra, y0, shift + 25 + b.extra, y0 + 1, .fur)       // 往前伸直的前爪
            tail(&back, b, x: s + 5.5, y: Double(base) + 9, wag: k.tailWag)
            hx = s + 21.5 + e + Double(k.headDX)
            hy = Double(y0) + 7.5 + Double(k.headDY)
        case .bellyUp:
            // 翻肚皮：背贴地，四只爪子朝天摇晃
            let br = k.breath
            body.ellipse(cx: s + 14 + e / 2, cy: Double(y0) + 3.8, rx: 7.2 + fat + e / 2, ry: 3.5 + fat, ink: { _, _ in .fur })
            body.rect(shift + 9, y0 + 7, shift + 10, y0 + 9 + br, .furShade)
            body.rect(shift + 12, y0 + 7, shift + 13, y0 + 10 - br, .fur)
            body.rect(shift + 17 + b.extra, y0 + 7, shift + 18 + b.extra, y0 + 10 - br, .furShade)
            body.rect(shift + 19 + b.extra, y0 + 7, shift + 20 + b.extra, y0 + 9 + br, .fur)
            tail(&back, b, x: s + 6.5, y: Double(y0) + 3.5, wag: k.tailWag)
            hx = s + 22.0 + e + Double(k.headDX)
            hy = Double(y0) + 6.8 + Double(k.headDY)
        case .cuddle:
            // 卷成圆团依偎打盹
            let br = Double(k.breath) * 0.4
            body.ellipse(cx: s + 15 + e / 3, cy: Double(y0) + 4.2 + br, rx: 6.4 + fat + e / 3, ry: 4.1 + fat + br, ink: { _, _ in .fur })
            tail(&back, b, x: s + 8.5, y: Double(y0) + 3.5, wag: 0)
            hx = s + 20.5 + e / 3 + Double(k.headDX)
            hy = Double(y0) + 6.8 + Double(k.headDY)
        }
        drawHead(&head, cx: hx, cy: hy, b, tilt: k.headTilt)

        g.stamp(back, outline: .silhouette)
        g.stamp(body, outline: .silhouette)
        g.stamp(head, outline: .silhouette)
        if b.ears == .floppy { floppyEar(&g, cx: hx, cy: hy) }
        paintMarks(&g, b, hx: hx, hy: hy, base: k.body == .stand ? base : y0 + 2, feet: y0)
        return drawFace(&g, k, b, cx: Int(hx.rounded(.down)), cy: Int(hy.rounded(.down)))
    }

    /// 走路时四条腿的位置：dx 前后挪，dy 抬起来多少。顺序：后远、后近、前远、前近
    private static func legOffsets(phase: Int, stride s: Int) -> [(dx: Int, dy: Int)] {
        switch phase {
        case 1: return [(s, 1), (-s, 0), (-s, 0), (s, 1)]
        case 3: return [(-s, 0), (s, 1), (s, 1), (-s, 0)]
        default: return [(0, 0), (0, 0), (0, 0), (0, 0)]
        }
    }

    /// 尾巴。(x, y) 是尾巴根附近
    private static func tail(_ p: inout Part, _ b: DogBuild, x: Double, y: Double, wag: Int) {
        let w = Double(wag)
        switch b.tail {
        case .curl:         // 卷在背上的大毛团（博美、柴犬、比熊）
            let cx = x + 1 + w * 0.8, cy = y + 4.5
            let r = b.fluffy ? 1.0 : 0.75
            p.ellipse(cx: cx, cy: cy, rx: 4.3 * r, ry: 3.4 * r) { px, py in
                let dx = Double(px) - cx, dy = Double(py) - cy
                return dx * dx / 4 + dy * dy / 2.2 < 1 ? .furShade : .fur      // 中间卷起来的地方暗一点
            }
            p.ellipse(cx: x + 4, cy: y + 2, rx: 2, ry: 2, ink: { _, _ in .fur })
        case .plume:        // 竖起来的大毛尾巴（哈士奇）
            p.ellipse(cx: x + w * 0.8, cy: y + 4, rx: 2.4, ry: 4.6) { _, py in Double(py) > y + 6.5 ? .furCream : .fur }
            p.ellipse(cx: x + 2.5, cy: y + 1, rx: 1.8, ry: 1.8, ink: { _, _ in .fur })
        case .stub:         // 柯基：屁股上一小撮
            p.ellipse(cx: x + 3, cy: y, rx: 1.6, ry: 1.4, ink: { _, _ in .fur })
        case .thin:         // 腊肠：细细的往后上方翘
            let x0 = Int(x) + 3, y0 = Int(y) - 1
            for i in 0..<6 {
                let tx = x0 - i, ty = y0 + i / 2 + (i >= 4 ? wag : 0)
                p.add(tx, ty, .fur)
                p.add(tx, ty - 1, .fur)
            }
        }
    }

    /// 圆脑袋 + 耳朵 + 嘴
    private static func drawHead(_ p: inout Part, cx: Double, cy: Double, _ b: DogBuild, tilt: Int = 0) {
        let r: Double = b.fluffy ? 5.6 : 5.0
        p.ellipse(cx: cx, cy: cy, rx: r, ry: r - 0.6, ink: { _, _ in .fur })
        let top = Int((cy + r - 0.6).rounded(.down))
        switch b.ears {
        case .small, .big:      // 立耳：小三角（大立耳更高更宽），歪头时左右耳一高一低
            let h = b.ears == .big ? 4 : 3
            for (idx, ex) in [Int(cx) - 4, Int(cx) + 1].enumerated() {
                let earLift = (idx == 0 && tilt < 0) || (idx == 1 && tilt > 0) ? 1 : 0
                for i in 0..<h {
                    let w = h - i
                    for x in 0..<w {
                        let inner = b.ears == .big ? (i <= 1 && x == 1 && w > 2) : (i == 0 && x > 0 && x < w - 1)
                        p.add(ex + x + i / 2, top + i + earLift, inner ? .innerEar : .fur)
                    }
                }
            }
        case .floppy:
            break               // 垂耳盖在头上，最后单独画
        }
        // 嘴
        let sn = Double(b.snout)
        p.ellipse(cx: cx + 4.3 + sn * 0.7, cy: cy - 1.5, rx: 2.2 + sn * 0.6, ry: 1.7, ink: { _, _ in .fur })
    }

    /// 垂下来的耳朵：盖在脑袋侧面，颜色深一点。只在耳朵后边和下边描一道线，
    /// 不然一圈黑框盖在白脸上，看起来像戴了个单片眼镜
    private static func floppyEar(_ g: inout PixelGrid, cx: Double, cy: Double) {
        let x = Int(cx) - 3, y = Int(cy)
        for yy in (y - 3)...(y + 3) {
            for xx in x...(x + 2) where !((yy == y - 3 || yy == y + 3) && xx != x + 1) { g[xx, yy] = .furShade }
        }
        for yy in (y - 2)...(y + 2) { g[x - 1, yy] = .outline }       // 后边
        g[x, y - 3] = .outline                                        // 下边
        g[x + 1, y - 4] = .outline
        g[x + 2, y - 3] = .outline
    }

    /// 身上的白色花纹：把一部分 .fur 换成 .furCream
    private static func paintMarks(_ g: inout PixelGrid, _ b: DogBuild, hx: Double, hy: Double, base: Int, feet: Int) {
        guard b.marks != .none else { return }
        for y in 0..<height {
            for x in 0..<width where g[x, y] == .fur {
                let dx = (Double(x) - hx) / 6, dy = (Double(y) - hy) / 5.5
                let inHead = dx * dx + dy * dy <= 1.15
                let white: Bool
                switch b.marks {
                case .bib:      // 柴犬、柯基：嘴边、脸颊、胸口、肚子、脚
                    white = (inHead && Double(y) < hy - 0.5 && Double(x) > hx - 2.5)
                        || (!inHead && Double(x) > hx - 5 && Double(y) < hy - 1 && y > base - 1)
                        || y <= feet + 1 || y == base
                case .mask:     // 哈士奇：脸的下半截和眼睛上面一点、胸口、肚子、腿
                    white = (inHead && (Double(y) < hy + 0.5 || (Double(x) > hx + 1 && Double(y) < hy + 2)))
                        || (!inHead && Double(x) > hx - 5 && Double(y) < hy - 1)
                        || y <= base
                case .none:
                    white = false
                }
                if white { g[x, y] = .furCream }
            }
        }
    }

    /// 眼睛、鼻子、舌头、嘴里叼的东西。直接点在画布上（不要描边）。返回嘴的位置
    private static func drawFace(_ g: inout PixelGrid, _ k: Look, _ b: DogBuild, cx: Int, cy: Int) -> (x: Int, y: Int) {
        // 黑豆眼（2×2）
        if k.eyesClosed {
            g[cx + 1, cy] = .outline
            g[cx + 2, cy] = .outline
        } else {
            for (dx, dy) in [(1, 0), (2, 0), (1, 1), (2, 1)] { g[cx + dx, cy + dy] = .eye }
        }
        // 鼻子
        let nx = cx + 6 + b.snout, ny = cy - 1
        for (dx, dy) in [(0, 0), (1, 0), (0, -1), (1, -1)] { g[nx + dx, ny + dy] = .dogNose }
        // 嘴巴和舌头
        if k.mouthOpen {
            g[nx - 1, ny - 2] = .outline
            g[nx, ny - 2] = .outline
            g[nx - 1, ny - 3] = .tongue
            g[nx, ny - 3] = .tongue
            g[nx - 2, ny - 3] = .outline
            g[nx + 1, ny - 3] = .outline
        } else if k.tongue {
            g[nx - 1, ny - 2] = .tongue
            g[nx, ny - 2] = .tongue
            g[nx - 1, ny - 3] = .tongue
            g[nx, ny - 3] = .blush
        }
        // 嘴里叼着的东西：牵引绳垂到地上 / 一个网球
        if k.leash {
            var x = nx - 1, y = ny - 2
            while y > foot {
                g[x, y] = .collar
                y -= 1
                if y % 3 == 0 { x += 1 }
            }
            g[x, foot] = .collar
            g[x + 1, foot] = .collar
            g[x + 2, foot] = .collarTag
        }
        if k.ball {
            for (dx, dy) in [(0, 0), (1, 0), (0, -1), (1, -1), (-1, -1), (2, -1), (0, -2), (1, -2)] {
                g[nx - 1 + dx, ny - 2 + dy] = .ball
            }
            g[nx, ny - 3] = .ballLine
        }
        return (nx - 1, ny - 2)
    }
}

/// 一只狗的图片缓存（每只狗的毛色不一样，所以每只狗一本）
final class DogArtBook {
    let look: DogLook
    let palette: Palette
    private var cache: [DogKey: (image: CGImage, box: GridBox, mouth: CGPoint)] = [:]

    init(look: DogLook, base: Palette) {
        self.look = look
        palette = look.palette(base: base)
    }

    /// mouth：嘴的位置（格，相对画布左下角）。叼球、连牵引绳用
    func sprite(_ key: DogKey) -> (image: CGImage, box: GridBox, mouth: CGPoint) {
        if let s = cache[key] { return s }
        let g = DogArtist.draw(key, breed: look.breed)
        let m = g.anchor.map { CGPoint(x: Double($0.x) + 0.5, y: Double($0.y) + 0.5) } ?? CGPoint(x: 28, y: 12)
        let s = (g.makeImage(palette: palette), g.boundingBox ?? GridBox(minX: 0, minY: 0, maxX: 0, maxY: 0), m)
        cache[key] = s
        return s
    }

    /// 坐着的样子，裁掉空白（商店图标、面板头像）
    func portrait() -> CGImage? {
        DogArtist.draw(DogKey(pose: .sit), breed: look.breed).makeCroppedImage(palette: palette)?.image
    }
}
