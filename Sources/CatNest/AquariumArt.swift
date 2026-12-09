#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// 鱼缸专用的颜色。
/// 颜料编号一共就那么多，这里"借"几个只在遛狗草地上用的编号，在鱼缸自己的调色板里换成水和小动物的颜色。
/// 只影响鱼缸自己画出来的图，别的地方的颜色不变。
enum AquaInk {
    static let water = Ink.sky
    static let waterLight = Ink.skyLight
    static let waterDeep = Ink.hill
    static let foam = Ink.cloud             // 水面的白色亮光、小泡泡
    static let air = Ink.cloudShade         // 水面上面、盖子下面那一截
    static let glass = Ink.hillDark         // 两边的玻璃
    static let gravel = Ink.dirt
    static let gravelDark = Ink.dirtDark
    static let pebblePink = Ink.flowerP
    static let pebbleBlue = Ink.flowerW
    static let goldfish = Ink.trunk
    static let goldfishBelly = Ink.trunkDark
    static let goldfishFin = Ink.flowerY
    static let clown = Ink.collar
    static let clownFin = Ink.collarTag
    static let orca = Ink.dogNose           // 虎鲸的黑
    static let orcaGray = Ink.furShade      // 背上的灰色鞍斑、白肚皮的阴影
    static let axolotl = Ink.fur
    static let axolotlBelly = Ink.furCream
    static let gill = Ink.ball
    static let gillTip = Ink.ballLine
    static let shell = Ink.grass
    static let shellDark = Ink.grassDark
    static let turtleSkin = Ink.grassLight
    static let jelly = Ink.feather1
    static let jellyLight = Ink.feather2
    static let jellyRim = Ink.feather3

    /// 这些编号在鱼缸里的真正颜色
    static let colors: [(Ink, UInt32)] = [
        (water, 0x6CC6EA), (waterLight, 0x9BDDF5), (waterDeep, 0x4FA9D8), (foam, 0xF2FBFF),
        (air, 0xDDF2FA), (glass, 0xB4E3F2),
        (gravel, 0xE2CFA6), (gravelDark, 0xBFA27A), (pebblePink, 0xF0A8A6), (pebbleBlue, 0x8DB3DE),
        (goldfish, 0xF7862F), (goldfishBelly, 0xFFC36B), (goldfishFin, 0xFFD98A),
        (clown, 0xFF8A2B), (clownFin, 0xE8661C),
        (orca, 0x2A2A38), (orcaGray, 0xC9CDD8),
        (axolotl, 0xF9B8CB), (axolotlBelly, 0xFFDDE6), (gill, 0xE86A9A), (gillTip, 0xC94C7E),
        (shell, 0x5DAA4E), (shellDark, 0x3F7F3A), (turtleSkin, 0xA9DB7F),
        (jelly, 0xC9A9F2), (jellyLight, 0xEADCFF), (jellyRim, 0xA27BE0),
    ]
}

/// 水里动物的几种样子
enum AquaPose: Hashable {
    case normal
    case mouth          // 张嘴（吃东西、啃水草）
    case side           // 虎鲸翻身翻到一半（侧着）
    case bellyUp        // 虎鲸翻身：肚皮朝上
    case shell          // 小乌龟缩进壳里
    case pulse          // 水母收缩
}

struct AquaSpriteKey: Hashable {
    var species: AquaSpecies
    var frame: Int
    var pose: AquaPose
    var facingLeft: Bool
}

/// 鱼缸的样子：每一级多大、水面在哪、水草在哪，还有每种小动物怎么画。
/// 坐标单位是像素格，原点在画布左下角，和别的家具一样。
enum AquariumArt {
    /// 画布按 3 级（最大）的尺寸来，上面多留十来行给爱心
    static let canvas = (w: 80, h: 60)
    /// 画布上第几格的左边线对准 pos.x（鱼缸的正中间）
    static let cx = 40
    static let foot = ToyArtist.foot

    /// 某一级鱼缸的尺寸
    struct Spec {
        let level: Int
        let half: Int           // 玻璃从中心线往左右各几格
        let surface: Int        // 水面那一行
        let glassTop: Int       // 玻璃最上面一行（再往上是盖子）
        var left: Int { AquariumArt.cx - half }
        var right: Int { AquariumArt.cx + half - 1 }
        var standTop: Int { AquariumArt.foot + 3 }      // 木头柜子最上面一行
        var glassBottom: Int { standTop + 1 }           // 缸底那条黑边
        var gravelTop: Int { glassBottom + (level >= 3 ? 4 : 3) }
        var lidBottom: Int { glassTop + 1 }
        var lidTop: Int { glassTop + 2 }
        var topRow: Int { lidTop + 1 }                  // 盖子上的小把手
        /// 能放东西的水里：左右两边玻璃里面
        var innerLeft: Int { left + 1 }
        var innerRight: Int { right - 1 }
    }

    static func spec(level: Int) -> Spec {
        switch AquariumRules.clampLevel(level) {
        case 1: return Spec(level: 1, half: 18, surface: foot + 24, glassTop: foot + 27)
        case 2: return Spec(level: 2, half: 26, surface: foot + 30, glassTop: foot + 34)
        default: return Spec(level: 3, half: 36, surface: foot + 35, glassTop: foot + 44)
        }
    }

    /// 鱼缸用的调色板：木头颜色跟着房间主题（base），水和小动物的颜色是固定的
    static func palette(base: Palette) -> Palette {
        base.with(AquaInk.colors.map { ($0.0, RGB(hex: $0.1)) })
    }

    /// 水草的位置（x）和高度，水草摆在哪一级都固定
    static func plants(level: Int) -> [(x: Int, height: Int)] {
        let s = spec(level: level)
        let h = s.surface - s.gravelTop
        switch s.level {
        case 1: return [(s.left + 5, h - 6), (s.right - 9, h - 10)]
        case 2: return [(s.left + 5, h - 6), (s.left + 18, h - 12), (s.right - 7, h - 8)]
        default: return [(s.left + 5, h - 8), (s.left + 13, h - 14), (s.right - 18, h - 10), (s.right - 6, h - 6)]
        }
    }

    /// 海葵（2 级起有；小丑鱼害怕时躲进去）
    static func anemoneX(level: Int) -> Int? {
        let s = spec(level: level)
        return s.level >= 2 ? s.cx(0.62) : nil
    }

    /// 冒泡泡的小石头在哪
    static func bubblerX(level: Int) -> Int { spec(level: level).right - 3 }

    // MARK: - 鱼缸本身

    /// 小石子的颜色：用坐标算一个"随机"数，每次画出来都一样
    private static func gravelInk(_ x: Int, _ y: Int, top: Int) -> Ink {
        let n = (x &* 73 &+ y &* 151 &+ x &* y &* 7) % 11
        if y == top && n % 3 == 0 { return AquaInk.gravelDark }
        switch n {
        case 0: return AquaInk.pebblePink
        case 4: return AquaInk.pebbleBlue
        case 2, 7: return AquaInk.gravelDark
        default: return AquaInk.gravel
        }
    }

    /// 水的颜色：上面浅、下面深，交界的地方像棋盘一样交错一下
    private static func waterInk(_ s: Spec, _ x: Int, _ y: Int) -> Ink {
        let fromTop = s.surface - y
        let fromBottom = y - s.gravelTop
        if fromTop <= 2 { return AquaInk.waterLight }
        if fromTop == 3 { return (x + y) % 2 == 0 ? AquaInk.waterLight : AquaInk.water }
        if fromBottom <= 4 { return AquaInk.waterDeep }
        if fromBottom == 5 { return (x + y) % 2 == 0 ? AquaInk.waterDeep : AquaInk.water }
        // 两道斜斜的光
        let ray1 = (x - s.left + fromTop) % 23
        if ray1 < 2 && fromTop < (s.surface - s.gravelTop) * 2 / 3 && (x + y) % 2 == 0 { return AquaInk.waterLight }
        return AquaInk.water
    }

    /// 画出整个鱼缸（不含水草和动物）：木柜子、缸底黑边、玻璃、水、沙子、石头、盖子
    static func drawTank(level: Int) -> PixelGrid {
        let s = spec(level: level)
        var g = PixelGrid(width: canvas.w, height: canvas.h)

        // 先把整个外形（柜子 + 缸 + 盖子）当一个部件盖上去，自动描一圈黑边
        var body = Part()
        for y in foot...s.standTop {
            for x in (s.left - 1)...(s.right + 1) { body.add(x, y, standInk(s, x, y)) }
        }
        for y in s.glassBottom...s.glassTop {
            for x in s.left...s.right { body.add(x, y, AquaInk.glass) }
        }
        for y in s.lidBottom...s.lidTop {
            for x in (s.left - 1)...(s.right + 1) { body.add(x, y, lidInk(s, x, y)) }
        }
        // 盖子上的小把手（喂食口）
        let hx = s.right - s.half / 2
        body.rect(hx - 2, s.topRow, hx + 1, s.topRow, .knob)
        g.stamp(body, outline: .full)

        // 缸底和缸顶的黑边
        for x in s.left...s.right {
            g[x, s.glassBottom] = .shelf
            g[x, s.glassTop] = .shelf
        }
        // 里面：沙子、水、水面上的空气
        for y in (s.glassBottom + 1)..<s.glassTop {
            for x in s.innerLeft...s.innerRight {
                if y <= s.gravelTop {
                    g[x, y] = gravelInk(x, y, top: s.gravelTop)
                } else if y <= s.surface {
                    g[x, y] = waterInk(s, x, y)
                } else {
                    g[x, y] = AquaInk.air
                }
            }
        }
        // 沙子表面不要太平：随便几格往上冒一点
        for x in s.innerLeft...s.innerRight where (x &* 37) % 7 == 0 {
            g[x, s.gravelTop + 1] = AquaInk.gravel
        }
        // 水面那一行亮一点
        for x in s.innerLeft...s.innerRight { g[x, s.surface] = AquaInk.waterLight }

        // 石头、冒泡石、海葵、（大鱼缸）宝箱
        decorate(&g, s)
        return g
    }

    /// 柜子：上沿亮、下沿暗；中间两扇小门
    private static func standInk(_ s: Spec, _ x: Int, _ y: Int) -> Ink {
        if y == s.standTop { return .woodLight }
        if y == foot { return .woodDark }
        if x == AquariumArt.cx || x == AquariumArt.cx - 1 { return .woodDark }
        if y == foot + 1 && (x == AquariumArt.cx - 3 || x == AquariumArt.cx + 2) { return .knob }
        return .wood
    }

    /// 盖子：深色，上面一行亮边；右边有一块浅色的小喂食口
    private static func lidInk(_ s: Spec, _ x: Int, _ y: Int) -> Ink {
        let hx = s.right - s.half / 2
        if abs(x - hx) <= 3 && x != hx + 3 { return y == s.lidTop ? .woodLight : .wood }
        return y == s.lidTop ? .woodLight : .woodDark
    }

    private static func decorate(_ g: inout PixelGrid, _ s: Spec) {
        let base = s.gravelTop + 1
        // 两块圆圆的石头
        var rocks = Part()
        let r1 = s.cx(0.30)
        rocks.ellipse(cx: Double(r1), cy: Double(base) + 0.5, rx: 3.2, ry: 2.2) { x, y in
            (x < r1 && y > base) ? .mouseGray : (y <= base ? .mouseDark : .mouseGray)
        }
        if s.level >= 2 {
            let r2 = s.cx(0.80)
            rocks.ellipse(cx: Double(r2), cy: Double(base), rx: 2.4, ry: 1.6) { _, y in y <= base ? .mouseDark : .mouseGray }
        }
        g.stamp(rocks, outline: .silhouette)
        g[r1 - 1, base + 2] = .white

        // 冒泡泡的小石头（右后角）
        let bx = bubblerX(level: s.level)
        var stone = Part()
        stone.rect(bx - 1, base, bx + 1, base + 1, .mouseDark)
        g.stamp(stone, outline: .silhouette)

        // 大鱼缸：一个小宝箱，金币闪闪
        if s.level >= 3 {
            let tx = s.cx(0.46)
            var chest = Part()
            chest.roundRect(tx - 3, base, tx + 3, base + 3, radius: 0) { x, y in
                if y == base + 3 { return .goldLight }
                if y == base + 2 { return .gold }
                return x == tx ? .goldDark : .wood
            }
            g.stamp(chest, outline: .silhouette)
            g[tx, base + 1] = .knob
        }

        // 海葵：一丛粉色的小触手（小丑鱼的家）
        if let ax = anemoneX(level: s.level) {
            var an = Part()
            for i in -3...3 {
                let h = 4 - abs(i) / 2 + (i % 2 == 0 ? 1 : 0)
                for y in base..<(base + h) { an.add(ax + i, y, y == base + h - 1 ? .heartLight : .pink) }
            }
            g.stamp(an, outline: .silhouette)
        }
    }

    /// 水草（会左右摇：frame 0 / 1）。单独一层，画在小动物后面
    static func drawPlants(level: Int, frame: Int) -> PixelGrid {
        var g = PixelGrid(width: canvas.w, height: canvas.h)
        let s = spec(level: level)
        let base = s.gravelTop + 1
        var p = Part()
        for (i, plant) in plants(level: level).enumerated() {
            let phase = Double(i) * 1.7 + Double(frame) * 0.9
            var lastX = plant.x
            for k in 0..<max(plant.height, 3) {
                let sway = sin(Double(k) / 3.2 + phase) * Double(k) / Double(max(plant.height, 1)) * 2.2
                let x = plant.x + Int(sway.rounded())
                let edge: Ink = (k / 3) % 2 == 0 ? .leafDark : .leaf
                p.add(x, base + k, .leaf)
                p.add(x + 1, base + k, edge)
                // 每隔几格长出一片小叶子
                if k > 2 && k % 4 == (i % 2) * 2 {
                    let side = (k / 4) % 2 == 0 ? -1 : 2
                    p.add(x + side, base + k + 1, .leaf)
                }
                lastX = x
            }
            p.add(lastX, base + max(plant.height, 3), .grassLight)
        }
        g.stamp(p, outline: .silhouette)
        return g
    }

    /// 前面的几丛小草（画在小动物前面，看起来有前后）
    static func drawFront(level: Int) -> PixelGrid {
        var g = PixelGrid(width: canvas.w, height: canvas.h)
        let s = spec(level: level)
        let base = s.gravelTop - 1
        var p = Part()
        let tufts: [Int] = s.level >= 2 ? [s.cx(0.12), s.cx(0.55), s.cx(0.9)] : [s.cx(0.15), s.cx(0.7)]
        for tx in tufts {
            p.add(tx - 1, base + 1, .leafDark)
            p.add(tx, base + 1, .leaf)
            p.add(tx, base + 2, .leaf)
            p.add(tx + 1, base + 1, .leaf)
            p.add(tx + 1, base + 2, .leafDark)
            p.add(tx + 2, base + 1, .leafDark)
            p.add(tx - 1, base + 2, .leaf)
            p.add(tx, base + 3, .grassLight)
        }
        g.stamp(p, outline: .silhouette)
        return g
    }

    /// 玻璃上的反光（半透明地盖在最前面）
    static func drawShine(level: Int) -> PixelGrid {
        var g = PixelGrid(width: canvas.w, height: canvas.h)
        let s = spec(level: level)
        let top = s.glassTop - 2
        // 左上角两道斜线
        for i in 0..<6 {
            g[s.innerLeft + 2 + i, top - 6 + i] = AquaInk.foam
            if i < 3 { g[s.innerLeft + 5 + i, top - 6 + i] = AquaInk.foam }
        }
        // 右边一条竖的
        var y = s.gravelTop + 4
        while y < s.surface - 3 {
            g[s.innerRight - 1, y] = AquaInk.foam
            y += y % 5 == 0 ? 2 : 1
        }
        return g
    }

    /// 水面上一闪一闪的亮光（3 帧轮流）
    static func drawSurface(level: Int, frame: Int) -> PixelGrid {
        var g = PixelGrid(width: canvas.w, height: canvas.h)
        let s = spec(level: level)
        for x in s.innerLeft...s.innerRight where (x + frame * 3) % 7 == 0 || (x + frame * 3) % 7 == 1 {
            g[x, s.surface] = AquaInk.foam
        }
        for x in s.innerLeft...s.innerRight where (x + frame * 2) % 11 == 0 {
            g[x, s.surface - 1] = AquaInk.foam
        }
        return g
    }

    // MARK: - 小东西：鱼食、泡泡、水珠

    static func flake(_ variant: Int) -> PixelGrid {
        var g = PixelGrid(width: 2, height: 1)
        g[0, 0] = variant % 2 == 0 ? .food : .foodLight
        if variant % 3 == 0 { g[1, 0] = .foodLight }
        return g
    }

    static func bubble(big: Bool) -> PixelGrid {
        if !big {
            var g = PixelGrid(width: 1, height: 1)
            g[0, 0] = AquaInk.foam
            return g
        }
        var g = PixelGrid(width: 3, height: 3)
        for (x, y) in [(1, 0), (0, 1), (2, 1), (1, 2)] { g[x, y] = AquaInk.foam }
        g[0, 2] = .bubbleShine
        return g
    }

    static func drop() -> PixelGrid {
        var g = PixelGrid(width: 1, height: 2)
        g[0, 0] = AquaInk.waterLight
        g[0, 1] = AquaInk.foam
        return g
    }

    // MARK: - 小动物

    /// 每种动物的画布大小（格）；动物的中心在画布正中间
    static func spriteSize(_ s: AquaSpecies) -> (w: Int, h: Int) {
        switch s {
        case .goldfish: return (14, 10)
        case .clownfish: return (14, 9)
        case .orca: return (24, 14)
        case .axolotl: return (18, 11)
        case .turtle: return (16, 10)
        case .jellyfish: return (12, 15)
        }
    }

    /// 画一只（朝右）。frame 0 / 1 是摆尾巴、划水的两帧
    static func creature(_ key: AquaSpriteKey) -> PixelGrid {
        let size = spriteSize(key.species)
        var g = PixelGrid(width: size.w, height: size.h)
        let f = key.frame % 2
        switch key.species {
        case .goldfish: goldfish(&g, f, key.pose)
        case .clownfish: clownfish(&g, f, key.pose)
        case .orca: orca(&g, f, key.pose)
        case .axolotl: axolotl(&g, f, key.pose)
        case .turtle: turtle(&g, f, key.pose)
        case .jellyfish: jellyfish(&g, f, key.pose)
        }
        if key.facingLeft { g.flipHorizontally() }
        return g
    }

    /// 金鱼：圆滚滚的橙色身子，浅色肚皮，后面一条分叉的大尾巴（两帧上下摆）
    private static func goldfish(_ g: inout PixelGrid, _ f: Int, _ pose: AquaPose) {
        let rows: [String] = f == 0 ? [
            ".......ff....",
            "f.....oooo...",
            "ff...oooooo..",
            "fff.oooooowo.",
            ".ffooooooeoo.",
            ".ffobbbbbbbp.",
            "ff..obbbbbb..",
            "f.....ff.....",
        ] : [
            ".......ff....",
            "......oooo...",
            "f....oooooo..",
            "ff..ooooooowo",
            "fffoooooooeo.",
            ".ffobbbbbbbp.",
            "fff.obbbbbb..",
            "ff....ff.....",
        ]
        let inks: [Character: Ink] = ["o": AquaInk.goldfish, "b": AquaInk.goldfishBelly, "f": AquaInk.goldfishFin,
                                      "e": .eye, "w": .white, "p": .blush]
        g.stamp(rowsPart(rows, x0: 0, y0: 1, inks), outline: .full)
        if pose == .mouth {
            if let mx = (0..<g.width).last(where: { g[$0, 5] != .clear && g[$0, 5] != .outline }) { g[mx, 5] = .outline }
        }
    }

    /// 用一行行字符画一个部件：每个字是一种颜料，'.' 是空的。第一行是最上面一行，左下角在 (x0, y0)
    static func rowsPart(_ rows: [String], x0: Int, y0: Int, _ inks: [Character: Ink]) -> Part {
        var p = Part()
        for (i, row) in rows.enumerated() {
            let y = y0 + rows.count - 1 - i
            for (j, ch) in row.enumerated() {
                if let ink = inks[ch] { p.add(x0 + j, y, ink) }
            }
        }
        return p
    }

    /// 小丑鱼：橙色身子，三条白色竖纹，鳍的边是深橙色
    private static func clownfish(_ g: inout PixelGrid, _ f: Int, _ pose: AquaPose) {
        var tail = Part()
        let pts: [(Int, Int)] = f == 0
            ? [(3, 4), (2, 4), (2, 5), (1, 5), (1, 6), (2, 3), (1, 3)]
            : [(3, 4), (2, 4), (2, 3), (1, 3), (1, 2), (2, 5), (1, 5)]
        for (x, y) in pts { tail.add(x, y, x == 1 ? .white : AquaInk.clown) }
        g.stamp(tail, outline: .full)

        var fin = Part()
        fin.add(6, 7, AquaInk.clownFin)
        fin.add(7, 7, AquaInk.clown)
        fin.add(8, 7, AquaInk.clownFin)
        g.stamp(fin, outline: .full)

        var body = Part()
        body.ellipse(cx: 7.5, cy: 4, rx: 4.4, ry: 2.5) { x, _ in
            if x == 5 || x == 9 { return .white }
            return AquaInk.clown
        }
        g.stamp(body, outline: .full)
        g[10, 5] = .eye
        g[11, 3] = .blush
        if pose == .mouth { g[12, 4] = .outline }
        g[6, 3] = AquaInk.clownFin
    }

    /// 小虎鲸（Q 版）：大圆头黑身子、白肚皮、眼睛上面白色的眼斑、高高的背鳍、灰色鞍斑
    private static func orca(_ g: inout PixelGrid, _ f: Int, _ pose: AquaPose) {
        var flukes = Part()
        let tailPts: [(Int, Int)] = f == 0
            ? [(5, 6), (4, 6), (3, 7), (2, 8), (1, 8), (3, 6), (2, 5), (1, 5)]
            : [(5, 6), (4, 6), (3, 5), (2, 4), (1, 4), (3, 6), (2, 7), (1, 7)]
        for (x, y) in tailPts { flukes.add(x, y, AquaInk.orca) }
        flukes.rect(5, 5, 6, 7, AquaInk.orca)
        g.stamp(flukes, outline: .full)

        var dorsal = Part()
        dorsal.add(11, 11, AquaInk.orca)
        dorsal.add(12, 11, AquaInk.orca)
        dorsal.add(11, 12, AquaInk.orca)
        dorsal.add(10, 12, AquaInk.orca)
        g.stamp(dorsal, outline: .full)

        var body = Part()
        body.ellipse(cx: 13.5, cy: 6.5, rx: 7.6, ry: 4.4) { x, y in
            // 白肚皮：下面一条弯弯的
            let belly = Double(y) < 4.6 + Double(x - 13) * 0.18 && x >= 9
            return belly ? .white : AquaInk.orca
        }
        g.stamp(body, outline: .full)
        // 眼斑（白色椭圆，眼睛在它前下方）
        for (x, y) in [(15, 8), (16, 8), (17, 8), (16, 9), (17, 9), (18, 9)] { g[x, y] = .white }
        g[18, 7] = .white
        g[19, 7] = .eye
        g[19, 8] = .white
        // 粉粉的脸颊、背上的灰色鞍斑
        g[19, 5] = .blush
        g[9, 9] = AquaInk.orcaGray
        g[8, 9] = AquaInk.orcaGray
        g[10, 4] = AquaInk.orcaGray
        // 胸鳍
        var flipper = Part()
        let fy = f == 0 ? 2 : 3
        flipper.add(13, fy, AquaInk.orca)
        flipper.add(14, fy, AquaInk.orca)
        flipper.add(12, fy + 1, AquaInk.orca)
        g.stamp(flipper, outline: .silhouette)
        if pose == .mouth { g[21, 5] = .outline }

        switch pose {
        case .bellyUp:
            flipVertically(&g)
        case .side:
            squash(&g)
        default:
            break
        }
    }

    /// 六角恐龙：粉粉的，头大大的，头后面三根毛茸茸的外鳃，一直在笑；脚一步一步走
    private static func axolotl(_ g: inout PixelGrid, _ f: Int, _ pose: AquaPose) {
        let gillsUp: [String] = [
            "..........G.G.....",
            "...........gGg....",
        ]
        let gillsDown: [String] = [
            "...........G.G....",
            "..........gGg.....",
        ]
        let body: [String] = [
            "...........gppppp.",
            "..ttt.....gpppeppp",
            ".ttppppppppppppppp",
            "tttpppppppppppmmpp",
            ".tbbbbbbbbbbbsbbb.",
        ]
        let legs: [String] = f == 0 ? [
            ".....l.....l......",
            "....ll....ll......",
        ] : [
            "......l.....l.....",
            "......ll....ll....",
        ]
        let rows = (f == 0 ? gillsUp : gillsDown) + body + legs
        let inks: [Character: Ink] = ["p": AquaInk.axolotl, "b": AquaInk.axolotlBelly, "t": AquaInk.axolotlBelly,
                                      "g": AquaInk.gill, "G": AquaInk.gillTip, "l": AquaInk.axolotl,
                                      "e": .eye, "m": .outline, "s": .blush]
        g.stamp(rowsPart(rows, x0: 0, y0: 1, inks), outline: .full)
        if pose == .mouth { g[16, 3] = .tongue }
    }

    /// 小乌龟：绿色圆壳上有深色花纹，浅绿色的头和小鳍；被吓到会缩进壳里
    private static func turtle(_ g: inout PixelGrid, _ f: Int, _ pose: AquaPose) {
        let hidden = pose == .shell
        var rows: [String] = [
            "....kkkkkk......",
            "...kkdkkdkk.....",
            "..kdkkdkkdkk.hh.",
            ".kkkdkkdkkkkhheh",
            "trrrrrrrrrrrhpmh",
        ]
        rows.append(f == 0 ? "..hh.......hh..." : ".hh.........hh..")
        if hidden {
            // 缩进壳里：只剩壳，头、脚、尾巴都不见了
            rows = rows.prefix(5).map { row in String(row.map { "kdr".contains($0) ? $0 : "." }) }
        }
        let inks: [Character: Ink] = ["k": AquaInk.shell, "d": AquaInk.shellDark, "r": AquaInk.shellDark,
                                      "h": AquaInk.turtleSkin, "t": AquaInk.turtleSkin,
                                      "e": .eye, "m": .outline, "p": .blush]
        g.stamp(rowsPart(rows, x0: 0, y0: hidden ? 2 : 1, inks), outline: .full)
        if pose == .mouth { g[15, 2] = .outline }
    }

    /// 水母：淡紫色的小伞，有一张小脸；下面几条软软的触手（收缩时伞变窄变高）
    private static func jellyfish(_ g: inout PixelGrid, _ f: Int, _ pose: AquaPose) {
        let tight = pose == .pulse
        var legs = Part()
        let tops = tight ? 8 : 7
        for (i, x0) in [3, 5, 7, 9].enumerated() {
            for y in 1...tops {
                let wave = ((y + f + i) / 2) % 2 == 0 ? 0 : (i < 2 ? -1 : 1)
                let x = x0 + (tight ? (x0 < 6 ? 1 : -1) : 0) + (y < 4 ? wave : 0)
                legs.add(x, y, y % 3 == 0 ? AquaInk.jellyRim : AquaInk.jellyLight)
            }
        }
        g.stamp(legs, outline: .none)

        var bell = Part()
        let rx: Double = tight ? 3.6 : 4.6
        let cy: Double = tight ? 9.5 : 9
        let ry: Double = tight ? 4.2 : 3.8
        bell.ellipse(cx: 6, cy: cy, rx: rx, ry: ry) { x, y in
            if y >= Int(cy) + 2 && x <= 4 { return AquaInk.jellyLight }
            return AquaInk.jelly
        }
        var dome = Part()
        let bottom = tight ? 8 : 8
        for p in bell.pixels where p.y >= bottom { dome.add(p.x, p.y, p.y == bottom ? AquaInk.jellyRim : p.ink) }
        g.stamp(dome, outline: .full)
        g[4, 10] = .eye
        g[8, 10] = .eye
        g[6, 9] = .outline
        g[3, 9] = .blush
        g[9, 9] = .blush
    }

    // MARK: - 小工具

    /// 上下翻过来（虎鲸肚皮朝上）
    static func flipVertically(_ g: inout PixelGrid) {
        let h = g.height
        for y in 0..<(h / 2) {
            for x in 0..<g.width {
                let a = g[x, y]
                g[x, y] = g[x, h - 1 - y]
                g[x, h - 1 - y] = a
            }
        }
    }

    /// 压扁一点（翻身翻到一半，侧着的样子）：每隔两行去掉一行，往中间收
    static func squash(_ g: inout PixelGrid) {
        let src = g
        let mid = g.height / 2
        for y in 0..<g.height {
            for x in 0..<g.width { g[x, y] = .clear }
        }
        var out = mid
        var y = mid
        while y < src.height {
            if (y - mid) % 3 != 2 {
                for x in 0..<src.width { g[x, out] = src[x, y] }
                out += 1
            }
            y += 1
        }
        out = mid - 1
        y = mid - 1
        while y >= 0 {
            if (mid - 1 - y) % 3 != 2 {
                for x in 0..<src.width { g[x, out] = src[x, y] }
                out -= 1
            }
            y -= 1
        }
    }

    /// 把 b 叠到 a 上（b 里透明的格子不盖）
    static func overlay(_ a: inout PixelGrid, _ b: PixelGrid, dx: Int = 0, dy: Int = 0) {
        for y in 0..<b.height {
            for x in 0..<b.width where b[x, y] != .clear { a[x + dx, y + dy] = b[x, y] }
        }
    }

    /// 商店图标：一个鱼缸，里面有水草和一条金鱼
    static func icon(level: Int) -> PixelGrid {
        var g = drawTank(level: level)
        overlay(&g, drawPlants(level: level, frame: 0))
        let s = spec(level: level)
        let fish = creature(AquaSpriteKey(species: .goldfish, frame: 0, pose: .normal, facingLeft: false))
        let size = spriteSize(.goldfish)
        overlay(&g, fish, dx: cx - size.w / 2 - 2, dy: (s.gravelTop + s.surface) / 2 - size.h / 2 + 1)
        overlay(&g, drawSurface(level: level, frame: 0))
        return g
    }

    /// 一只小动物的半个身子有多大（格）：从画出来的样子量出来
    static func bodyHalf(_ s: AquaSpecies) -> (w: Double, h: Double) {
        halves[s] ?? (3, 3)
    }

    /// 第一次用到时量一遍，记下来
    private static let halves: [AquaSpecies: (w: Double, h: Double)] = {
        var out: [AquaSpecies: (w: Double, h: Double)] = [:]
        for s in AquaSpecies.allCases { out[s] = measure(s) }
        return out
    }()

    private static func measure(_ s: AquaSpecies) -> (w: Double, h: Double) {
        let g = creature(AquaSpriteKey(species: s, frame: 0, pose: .normal, facingLeft: false))
        let size = spriteSize(s)
        guard let box = g.boundingBox else { return (3, 3) }
        let cxs = Double(size.w) / 2, cys = Double(size.h) / 2
        let w = max(cxs - Double(box.minX), Double(box.maxX + 1) - cxs)
        let h = max(cys - Double(box.minY), Double(box.maxY + 1) - cys)
        return (w, h)
    }
}

extension AquariumArt.Spec {
    /// 鱼缸里从左到右某个比例的位置（0 = 左边玻璃，1 = 右边玻璃）
    func cx(_ k: Double) -> Int {
        innerLeft + Int((Double(innerRight - innerLeft) * k).rounded())
    }
}
