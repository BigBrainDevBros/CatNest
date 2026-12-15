import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// 10 种玩具。rawValue 会写进存档。
enum ToyKind: String, Codable, CaseIterable {
    case yarn, bell, mouse, wand, laser, box, scratcher, fish, catnip, bubbles

    var displayName: String {
        switch self {
        case .yarn: return L10n.tr("Yarn Ball", "毛线球", "毛線球")
        case .bell: return L10n.tr("Bell Ball", "铃铛球", "鈴鐺球")
        case .mouse: return L10n.tr("Wind-up Mouse", "发条老鼠", "發條老鼠")
        case .wand: return L10n.tr("Feather Wand", "逗猫棒", "逗貓棒")
        case .laser: return L10n.tr("Laser Pointer", "激光笔", "雷射筆")
        case .box: return L10n.tr("Cardboard Box", "纸箱", "紙箱")
        case .scratcher: return L10n.tr("Scratching Post", "猫抓柱", "貓抓柱")
        case .fish: return L10n.tr("Fish Plush", "小鱼玩偶", "小魚玩偶")
        case .catnip: return L10n.tr("Catnip Pouch", "猫薄荷包", "貓薄荷包")
        case .bubbles: return L10n.tr("Bubble Machine", "泡泡机", "泡泡機")
        }
    }

    /// 玩具窗口的画布大小（像素格），包含给特效（音符、泡泡……）留的空间
    var canvas: (w: Int, h: Int) {
        switch self {
        case .yarn: return (20, 14)
        case .bell: return (14, 22)
        case .mouse: return (20, 10)
        case .wand: return (26, 30)
        case .laser: return (14, 8)
        case .box: return (28, 18)
        case .scratcher: return (18, 26)
        case .fish: return (18, 12)
        case .catnip: return (16, 24)
        case .bubbles: return (34, 72)
        }
    }

    /// 在地上滑动时的摩擦（越大停得越快）
    var friction: CGFloat {
        switch self {
        case .yarn: return 150
        case .bell: return 90
        case .mouse: return 280
        default: return 600
        }
    }

    /// 落地时弹起来的程度（0 = 不弹）
    var bounciness: CGFloat {
        switch self {
        case .bell: return 0.55
        case .yarn: return 0.3
        case .mouse, .fish, .catnip: return 0.2
        default: return 0
        }
    }

    /// 猫有多喜欢自己去玩它（随机选择的权重）
    var interest: Double {
        switch self {
        case .yarn: return 7
        case .bell, .mouse, .box, .fish: return 5
        case .scratcher, .catnip: return 4
        case .wand: return 3
        case .laser, .bubbles: return 2
        }
    }
}

/// 存档里的一条玩具记录
struct ToyState: Codable {
    var kind: ToyKind
    var inCabinet: Bool
    var x: Double?          // 在地上的位置；nil = 还没摆好
    var slot: Int?          // 在置物架的第几格（0~9）；老存档没有这一项
}

/// 玩具的几种画法
enum ToyVariant: Hashable {
    case normal
    case held           // 逗猫棒被拎起来
    case on             // 激光笔 / 泡泡机打开了
    case boxBack        // 纸箱后半边（猫在里面时，画在猫后面）
    case boxFront       // 纸箱前半边（画在猫前面，挡住身子）
}

struct ToyKey: Hashable {
    var kind: ToyKind
    var frame: Int = 0
    var variant: ToyVariant = .normal
    var facingLeft = false
}

/// 用代码画玩具。每个玩具的底边都在 foot 行，水平居中。
enum ToyArtist {
    static let foot = 1

    static func draw(_ key: ToyKey) -> PixelGrid {
        let (w, h) = key.kind.canvas
        var g = PixelGrid(width: w, height: h)
        let cx = w / 2
        switch key.kind {
        case .yarn: yarn(&g, cx, key.frame)
        case .bell: bell(&g, cx, key.frame)
        case .mouse: mouse(&g, cx, key.frame)
        case .wand: key.variant == .held ? wandHeld(&g, cx, h, key.frame) : wandFloor(&g, cx, key.frame)
        case .laser: laser(&g, cx, on: key.variant == .on)
        case .box: box(&g, cx, key.variant)
        case .scratcher: scratcher(&g, cx, key.frame)
        case .fish: fish(&g, cx, key.frame)
        case .catnip: catnip(&g, cx)
        case .bubbles: bubbleMachine(&g, cx, on: key.variant == .on, frame: key.frame)
        }
        if key.facingLeft { g.flipHorizontally() }
        return g
    }

    // MARK: - 各个玩具

    /// 毛线球：圆球 + 斜纹（滚动时纹路移动）+ 拖在地上的线头
    private static func yarn(_ g: inout PixelGrid, _ cx: Int, _ frame: Int) {
        var p = Part()
        let cy = foot + 4
        p.ellipse(cx: Double(cx), cy: Double(cy), rx: 4.4, ry: 4.4) { x, y in
            if x - cx <= -2 && y - cy >= 2 { return .yarnLight }
            return (x + y + frame) % 3 == 0 ? .yarnDark : .yarn
        }
        for (x, y) in [(cx - 5, foot), (cx - 6, foot), (cx - 7, foot + 1), (cx - 8, foot + 1)] { p.add(x, y, .yarn) }
        g.stamp(p, outline: .full)
    }

    /// 铃铛球：金色小球，中间一道缝，顶上一个蝴蝶结
    private static func bell(_ g: inout PixelGrid, _ cx: Int, _ frame: Int) {
        var p = Part()
        let cy = foot + 3
        p.ellipse(cx: Double(cx), cy: Double(cy), rx: 3.4, ry: 3.4) { x, y in
            let slit = frame % 2 == 0 ? (y == cy && abs(x - cx) <= 2) : (x == cx && abs(y - cy) <= 2)
            if slit { return .goldDark }
            if x - cx <= -1 && y - cy >= 1 { return .goldLight }
            return .gold
        }
        p.add(cx, cy + 4, .pink); p.add(cx - 1, cy + 5, .pink); p.add(cx + 1, cy + 5, .pink)
        g.stamp(p, outline: .full)
    }

    /// 发条老鼠：灰色身子、粉耳朵、背上一把会转的钥匙
    private static func mouse(_ g: inout PixelGrid, _ cx: Int, _ frame: Int) {
        var tail = Part()
        for (x, y) in [(cx - 5, foot + 2), (cx - 6, foot + 1), (cx - 7, foot + 1), (cx - 8, foot + 2)] { tail.add(x, y, .pink) }
        g.stamp(tail, outline: .silhouette)

        var body = Part()
        body.roundRect(cx - 4, foot + 1, cx + 4, foot + 4, radius: 2) { _, y in y == foot + 1 ? .mouseDark : .mouseGray }
        body.add(cx + 5, foot + 2, .mouseGray)
        body.add(cx + 5, foot + 3, .mouseGray)
        body.add(cx + 2, foot + 5, .mouseGray); body.add(cx + 3, foot + 5, .mouseGray); body.add(cx + 2, foot + 6, .mouseGray)
        body.add(cx - 2 + frame % 2, foot, .mouseDark)
        body.add(cx + 2 - frame % 2, foot, .mouseDark)
        g.stamp(body, outline: .silhouette)
        g[cx + 6, foot + 2] = .pink
        g[cx + 3, foot + 3] = .outline
        g[cx + 2, foot + 5] = .pink

        var key = Part()
        key.add(cx - 1, foot + 5, .goldDark)
        if frame % 2 == 0 {
            key.add(cx - 2, foot + 6, .gold); key.add(cx, foot + 6, .gold)
        } else {
            key.add(cx - 1, foot + 6, .gold); key.add(cx - 1, foot + 7, .gold)
        }
        g.stamp(key, outline: .silhouette)
    }

    /// 逗猫棒（躺在地上）：木棒 + 绳子 + 一簇彩色羽毛
    private static func wandFloor(_ g: inout PixelGrid, _ cx: Int, _ frame: Int) {
        var stick = Part()
        stick.line(cx - 11, foot, cx + 1, foot + 2, .wood)
        stick.add(cx - 11, foot + 1, .woodDark)
        g.stamp(stick, outline: .silhouette)
        var string = Part()
        string.line(cx + 2, foot + 2, cx + 5, foot + 1, .outline)
        g.stamp(string, outline: .none)
        var feather = Part()
        let wiggle = frame % 2
        for (dx, dy) in [(0, 0), (1, 0), (2, 0), (-1, 1), (0, 1), (1, 1), (2, 1), (3, 1), (0, 2), (1, 2), (2, 2), (3, 2), (4, 2), (2, 3), (3, 3), (4, 3 + wiggle)] {
            let x = cx + 7 + dx, y = foot + dy
            feather.add(x, y, [Ink.feather1, .feather2, .feather3][(dx + dy + 3) % 3])
        }
        g.stamp(feather, outline: .full)
    }

    /// 逗猫棒（被拎起来）：棒子竖着，下面吊着羽毛，跟着手的动作左右摆
    private static func wandHeld(_ g: inout PixelGrid, _ cx: Int, _ h: Int, _ frame: Int) {
        let sway = frame - 1            // frame 0/1/2 → 向左 / 中间 / 向右
        var stick = Part()
        stick.rect(cx, h - 10, cx, h - 2, .wood)
        stick.rect(cx, h - 3, cx, h - 2, .woodDark)
        g.stamp(stick, outline: .full)
        var string = Part()
        string.line(cx, h - 11, cx + sway, h - 16, .outline)
        g.stamp(string, outline: .none)
        var feather = Part()
        let fx = cx + sway, fy = h - 21
        for dy in 0..<5 {
            let half = dy == 0 || dy == 4 ? 1 : 2
            for dx in -half...half { feather.add(fx + dx, fy + dy, [Ink.feather1, .feather2, .feather3][(dx + dy + 6) % 3]) }
        }
        g.stamp(feather, outline: .full)
        g.anchor = (fx, fy + 1)         // 羽毛尖：猫跳起来要够到的地方
    }

    /// 激光笔：深色小笔，打开时笔尖亮红光
    private static func laser(_ g: inout PixelGrid, _ cx: Int, on: Bool) {
        var p = Part()
        p.rect(cx - 4, foot, cx + 3, foot + 1, .laserBody)
        p.add(cx + 4, foot, on ? .laserRed : .laserBody)
        p.add(cx + 4, foot + 1, on ? .laserRed : .laserBody)
        p.add(cx - 1, foot + 2, on ? .laserRed : .gold)
        g.stamp(p, outline: .full)
        if on { g[cx + 6, foot] = .laserGlow; g[cx + 6, foot + 1] = .laserGlow }
    }

    /// 纸箱：前面一块纸板，上面敞口，两片盖子往外翻
    private static func box(_ g: inout PixelGrid, _ cx: Int, _ variant: ToyVariant) {
        let x0 = cx - 10, x1 = cx + 9
        if variant != .boxFront {
            var back = Part()
            back.rect(x0 + 1, foot + 9, x1 - 1, foot + 11, .cardboardDark)        // 后面那片盖子
            back.rect(x0 + 1, foot + 8, x1 - 1, foot + 8, .shelfDark)            // 箱子里面（黑黑的）
            for i in 0..<3 {                                                     // 左右两片盖子
                back.rect(x0 - 1 - i, foot + 9 + i, x0 - i, foot + 9 + i, .cardboard)
                back.rect(x1 + i, foot + 9 + i, x1 + 1 + i, foot + 9 + i, .cardboard)
            }
            g.stamp(back, outline: .full)
        }
        if variant != .boxBack {
            var front = Part()
            front.roundRect(x0, foot, x1, foot + 7, radius: 0) { x, y in
                if y == foot + 7 { return .cardboardLight }                      // 上沿
                if x == x0 || x == x1 { return .cardboardDark }
                if y == foot + 4 && abs(x - cx) <= 1 { return .cardboardDark }   // 把手洞
                return .cardboard
            }
            g.stamp(front, outline: variant == .boxFront ? .full : .silhouette)
        }
    }

    /// 猫抓柱：底座 + 麻绳柱子 + 顶盖 + 吊着的小绒球
    private static func scratcher(_ g: inout PixelGrid, _ cx: Int, _ frame: Int) {
        var p = Part()
        p.rect(cx - 5, foot, cx + 4, foot + 1, .wood)
        p.rect(cx - 5, foot, cx + 4, foot, .woodDark)
        p.roundRect(cx - 2, foot + 2, cx + 1, foot + 17, radius: 0) { _, y in (y + frame) % 2 == 0 ? .sisalDark : .sisal }
        p.rect(cx - 3, foot + 18, cx + 2, foot + 19, .wood)
        p.rect(cx - 3, foot + 19, cx + 2, foot + 19, .woodLight)
        g.stamp(p, outline: .full)
        var ball = Part()
        let sway = frame % 2
        ball.line(cx + 3, foot + 18, cx + 4 + sway, foot + 15, .outline)
        ball.rect(cx + 3 + sway, foot + 12, cx + 5 + sway, foot + 14, .yarn)
        g.stamp(ball, outline: .silhouette)
    }

    /// 小鱼玩偶：蓝身子、白肚皮、橙色尾巴
    private static func fish(_ g: inout PixelGrid, _ cx: Int, _ frame: Int) {
        var p = Part()
        let flap = frame % 2
        for (dx, dy) in [(-4, 3), (-5, 2), (-5, 3), (-5, 4), (-6, 1 + flap), (-6, 2), (-6, 3), (-6, 4), (-6, 5 - flap)] {
            p.add(cx + dx, foot + dy, .fishOrange)
        }
        p.ellipse(cx: Double(cx + 1), cy: Double(foot + 3), rx: 5, ry: 2.6) { _, y in y <= foot + 2 ? .fishLight : .fishBlue }
        p.add(cx, foot + 6, .fishOrange); p.add(cx + 1, foot + 6, .fishOrange)
        g.stamp(p, outline: .full)
        g[cx + 4, foot + 4] = .outline
        g[cx + 6, foot + 3] = .pink
    }

    /// 猫薄荷包：小布袋，印着叶子，口上扎着绳，冒出一片叶子
    private static func catnip(_ g: inout PixelGrid, _ cx: Int) {
        var p = Part()
        p.roundRect(cx - 3, foot, cx + 3, foot + 6, radius: 2) { x, y in
            [(cx - 1, foot + 2), (cx + 1, foot + 4), (cx - 2, foot + 4), (cx + 2, foot + 1)].contains(where: { $0 == (x, y) }) ? .leaf : .cloth
        }
        p.rect(cx - 1, foot + 7, cx + 1, foot + 7, .clothDark)
        p.add(cx - 2, foot + 8, .cloth); p.add(cx + 2, foot + 8, .cloth)
        p.add(cx, foot + 9, .leaf); p.add(cx + 1, foot + 10, .leaf); p.add(cx, foot + 10, .leafDark)
        g.stamp(p, outline: .full)
    }

    /// 泡泡机：蓝色小盒子（有张笑脸），顶上一个吹泡泡的圈
    private static func bubbleMachine(_ g: inout PixelGrid, _ cx: Int, on: Bool, frame: Int) {
        var p = Part()
        p.roundRect(cx - 4, foot, cx + 4, foot + 4, radius: 1) { _, y in y == foot ? .plasticDark : .plastic }
        p.add(cx, foot + 5, .plasticDark)
        g.stamp(p, outline: .full)
        g[cx - 2, foot + 3] = .outline
        g[cx + 2, foot + 3] = .outline
        g[cx - 1, foot + 1] = .outline; g[cx, foot + 1] = .outline; g[cx + 1, foot + 1] = .outline
        var ring = Part()
        for (dx, dy) in [(-1, 0), (0, 0), (1, 0), (-2, 1), (2, 1), (-2, 2), (2, 2), (-1, 3), (0, 3), (1, 3)] {
            ring.add(cx + dx, foot + 6 + dy, .bubble)
        }
        if on && frame % 2 == 1 { ring.add(cx, foot + 7, .bubbleShine); ring.add(cx, foot + 8, .bubble) }
        g.stamp(ring, outline: .silhouette)
    }

    // MARK: - 小特效图

    static func particleGrid(_ kind: Particle.Kind) -> PixelGrid {
        switch kind {
        case .heart: return PixelGrid.fromRows([".#.#.", "#o###", "#####", ".###.", "..#.."], main: .heart, highlight: .heartLight)
        case .zzz: return PixelGrid.fromRows(["####", "..#.", ".#..", "####"], main: .zzz, highlight: .zzz)
        case .note: return PixelGrid.fromRows(["..##", "..#.", "..#.", "###.", "###."], main: .note, highlight: .note)
        case .leaf: return PixelGrid.fromRows([".##", "#o."], main: .leaf, highlight: .leafDark)
        case .sparkle: return PixelGrid.fromRows([".#.", "#o#", ".#."], main: .sparkle, highlight: .bubbleShine, outline: false)
        case .bubble: return PixelGrid.fromRows([".###.", "#o..#", "#...#", "#...#", ".###."], main: .bubble, highlight: .bubbleShine, outline: false)
        case .bigBubble: return PixelGrid.fromRows(["..###..", ".#o..#.", "#o....#", "#.....#", "#.....#", ".#...#.", "..###.."],
                                                   main: .bubble, highlight: .bubbleShine, outline: false)
        case .pop: return PixelGrid.fromRows(["#...#", ".#.#.", ".....", ".#.#.", "#...#"], main: .bubble, highlight: .bubble, outline: false)
        case .fish: return PixelGrid.fromRows(["o..###.", "oo#####", "o..###."], main: .fishBlue, highlight: .fishOrange)
        case .drop: return PixelGrid.fromRows([".#.", "###", "#o#", ".#."], main: .plastic, highlight: .bubbleShine)
        case .gloom: return PixelGrid.fromRows([".###.", "#####", "o.o.o"], main: .mouseDark, highlight: .plastic)
        case .laserDot: return PixelGrid.fromRows([".ooo.", "o###o", "o###o", "o###o", ".ooo."], main: .laserRed, highlight: .laserGlow, outline: false)
        }
    }

    // MARK: - 柜子和置物架

    static let cabinetCanvas = (w: 26, h: 18)
    /// 柜子顶面所在的行（猫站在它上面一行）
    static let cabinetTopRow = foot + 14

    /// 小橱柜。打开时两扇门往外翻，里面能看到隔板
    static func cabinet(open: Bool, storedCount: Int) -> PixelGrid {
        let (w, h) = cabinetCanvas
        var g = PixelGrid(width: w, height: h)
        let cx = w / 2
        var p = Part()
        p.rect(cx - 7, foot, cx - 6, foot, .woodDark)                       // 两只小脚
        p.rect(cx + 6, foot, cx + 7, foot, .woodDark)
        p.roundRect(cx - 8, foot + 1, cx + 8, foot + 12, radius: 0) { x, y in
            if open && x > cx - 8 && x < cx + 8 && y > foot + 1 && y < foot + 12 {
                return y == foot + 6 ? .woodDark : .shelf                    // 柜子里：隔板 + 暗色背板
            }
            if x == cx - 8 || y == foot + 12 { return .woodLight }
            if x == cx + 8 || y == foot + 1 { return .woodDark }
            if !open && x == cx { return .woodDark }                         // 两扇门中间的缝
            if !open && (y == foot + 3 || y == foot + 10) && abs(x - cx) >= 2 && abs(x - cx) <= 6 { return .woodDark }
            return .wood
        }
        p.rect(cx - 9, foot + 13, cx + 9, foot + 13, .wood)                 // 顶板
        p.rect(cx - 9, foot + 14, cx + 9, foot + 14, .woodLight)
        if open {                                                           // 打开的门板（往两边翻开）
            p.roundRect(cx - 12, foot + 1, cx - 10, foot + 12, radius: 0) { x, _ in x == cx - 12 ? .woodDark : .wood }
            p.roundRect(cx + 10, foot + 1, cx + 12, foot + 12, radius: 0) { x, _ in x == cx + 12 ? .woodDark : .wood }
        }
        g.stamp(p, outline: .full)
        if open {
            g[cx - 11, foot + 7] = .knob
            g[cx + 11, foot + 7] = .knob
            // 隔板上放着几个小玩具（彩色小点）
            let colors: [Ink] = [.yarn, .gold, .fishBlue, .leaf, .feather1, .cardboard, .mouseGray, .plastic, .sisal, .laserRed]
            for i in 0..<min(storedCount, 10) {
                let x = cx - 6 + (i % 5) * 3, y = i < 5 ? foot + 7 : foot + 2
                g[x, y] = colors[i]; g[x + 1, y] = colors[i]
            }
        } else {
            g[cx - 2, foot + 7] = .knob
            g[cx + 2, foot + 7] = .knob
        }
        return g
    }

    /// 置物架（打开柜子时弹出来的面板）：木框，两层，每层 5 个格子
    static let shelfSize = (w: 74, h: 32)
    static let slotSize = 12

    /// 第 i 个格子左下角的位置（像素格）
    static func slotOrigin(_ i: Int) -> (x: Int, y: Int) {
        let row = i / 5, col = i % 5
        return (3 + col * 14, row == 0 ? 18 : 3)
    }

    static func shelf() -> PixelGrid {
        let (w, h) = shelfSize
        var g = PixelGrid(width: w, height: h)
        var p = Part()
        p.roundRect(1, 1, w - 2, h - 2, radius: 1) { x, y in
            if x <= 2 || x >= w - 3 || y <= 2 || y >= h - 3 { return (x + y) % 7 == 0 ? .woodDark : .wood }   // 木框
            if y == 16 || y == 17 { return .woodLight }                                                     // 中间隔板
            return .shelfDark
        }
        g.stamp(p, outline: .full)
        for i in 0..<10 {
            let o = slotOrigin(i)
            for y in o.y..<(o.y + slotSize) {
                for x in o.x..<(o.x + slotSize) {
                    let edge = x == o.x || y == o.y + slotSize - 1
                    g[x, y] = edge ? .shelf : .slot
                }
            }
        }
        return g
    }
}

/// 玩具图片缓存（和猫的 SpriteBook 一个思路）
final class ToyArtBook {
    private let basePalette = Palette(coat: Coat(base: .orange, tabby: false, whiteSpotting: 0))
    private(set) var palette = Palette(coat: Coat(base: .orange, tabby: false, whiteSpotting: 0))
    private(set) var activeTheme: RoomTheme = .classicWood
    private var cache: [ToyKey: Sprite] = [:]
    private var cropCache: [ToyKey: (image: CGImage, box: GridBox)] = [:]
    private var particleCache: [Particle.Kind: CGImage] = [:]
    private var cachedShelf: CGImage?
    private var cachedSlotHighlight: CGImage?

    func apply(theme: RoomTheme) {
        guard theme != activeTheme else { return }
        activeTheme = theme
        palette = basePalette.with(theme.paletteOverrides)
        cache.removeAll()
        cropCache.removeAll()
        cabinetCache.removeAll()
        cachedShelf = nil
        cachedSlotHighlight = nil
    }

    func sprite(_ key: ToyKey) -> Sprite {
        if let s = cache[key] { return s }
        let grid = ToyArtist.draw(key)
        let anchor = grid.anchor.map { CGPoint(x: Double($0.x) + 0.5, y: Double($0.y) + 0.5) }
        let s = Sprite(image: grid.makeImage(palette: palette),
                       box: grid.boundingBox ?? GridBox(minX: 0, minY: 0, maxX: 0, maxY: 0), anchor: anchor)
        cache[key] = s
        return s
    }

    /// 只有玩具本身的那块（叼在猫嘴里、放在柜子格子里时用）
    func cropped(_ key: ToyKey) -> (image: CGImage, box: GridBox) {
        if let c = cropCache[key] { return c }
        let c = ToyArtist.draw(key).makeCroppedImage(palette: palette)!
        cropCache[key] = c
        return c
    }

    private var mouthSticks: [Int: CGImage] = [:]

    /// 猫嘴边的猫条（step 0...2，越大越短）
    func mouthStick(step: Int, facingLeft: Bool) -> CGImage {
        let k = step * 2 + (facingLeft ? 1 : 0)
        if let img = mouthSticks[k] { return img }
        let img = TreatArt.mouthStick(step: step, facingLeft: facingLeft).makeImage(palette: palette)
        mouthSticks[k] = img
        return img
    }

    func particle(_ kind: Particle.Kind) -> CGImage {
        if let img = particleCache[kind] { return img }
        let img = ToyArtist.particleGrid(kind).makeImage(palette: palette)
        particleCache[kind] = img
        return img
    }

    private var cabinetCache: [String: CGImage] = [:]
    func cabinet(open: Bool, stored: Int) -> CGImage {
        let k = "\(open)-\(stored)"
        if let img = cabinetCache[k] { return img }
        let img = ToyArtist.cabinet(open: open, storedCount: stored).makeImage(palette: palette)
        cabinetCache[k] = img
        return img
    }

    var shelf: CGImage {
        if let img = cachedShelf { return img }
        let img = ToyArtist.shelf().makeImage(palette: palette)
        cachedShelf = img
        return img
    }

    /// 拖动玩具经过置物架时，目标格子亮起来
    var slotHighlight: CGImage {
        if let img = cachedSlotHighlight { return img }
        var g = PixelGrid(width: ToyArtist.slotSize, height: ToyArtist.slotSize)
        for y in 0..<ToyArtist.slotSize {
            for x in 0..<ToyArtist.slotSize { g[x, y] = .woodLight }
        }
        let img = g.makeImage(palette: palette)
        cachedSlotHighlight = img
        return img
    }
}
