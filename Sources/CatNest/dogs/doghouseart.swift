#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// 狗窝的规则：几级住几只、多少小鱼干。都是纯计算，方便写测试。
enum DogHouseRules {
    static let maxLevel = 3
    /// 每一级住得下几只狗（3 级正好住满家里最多的 4 只）
    static let capacities = [1, 2, 4]
    /// 买狗窝、升到 2 级、升到 3 级要多少小鱼干
    static let prices = [120, 200, 300]

    /// 级数夹在 1...3 之间（存档被改坏了也不会出错）
    static func clampLevel(_ level: Int) -> Int { min(max(level, 1), maxLevel) }

    static func capacity(level: Int) -> Int { capacities[clampLevel(level) - 1] }

    /// 下一步要花多少：level 是 nil 表示还没买；满级了返回 nil
    static func nextPrice(level: Int?) -> Int? {
        guard let level else { return prices[0] }
        let lv = clampLevel(level)
        return lv < maxLevel ? prices[lv] : nil
    }
}

/// 狗窝里住着谁。只管名单（不管画图），写成泛型是为了测试时不用真的造一只狗。
struct HouseRoster<Member: AnyObject> {
    private(set) var members: [Member] = []
    var capacity: Int

    init(capacity: Int) {
        self.capacity = capacity
    }

    var hasRoom: Bool { members.count < capacity }

    func contains(_ m: Member) -> Bool { members.contains { $0 === m } }

    /// 住进来：满了、或者已经在里面了，就返回 false
    @discardableResult
    mutating func add(_ m: Member) -> Bool {
        guard hasRoom, !contains(m) else { return false }
        members.append(m)
        return true
    }

    mutating func remove(_ m: Member) {
        members.removeAll { $0 === m }
    }

    /// 只留下 keep 返回 true 的（比如狗被送走了，就从名单里去掉）
    mutating func prune(keep: (Member) -> Bool) {
        members.removeAll { !keep($0) }
    }
}

/// 狗窝的样子：每一级多大、门开在哪、狗头露在门口哪里。
/// 坐标单位是像素格，原点在画布左下角，和别的家具一样。
enum DogHouseArt {
    /// 画布按 3 级（最大）的尺寸来，上面多留十几行给 Zzz 和爱心
    static let canvas = (w: 68, h: 54)
    /// 画布上第几格的左边线对准 pos.x（狗窝的正中间）
    static let cx = 34
    static let foot = ToyArtist.foot
    /// 屋顶比墙两边各宽出几格（屋檐）
    static let overhang = 3

    /// 一个门洞：左右两边、最上面一行、门里能并排露几个狗头
    struct Door {
        let x0: Int
        let x1: Int
        let top: Int
        let slots: Int
        var bottom: Int { DogHouseArt.foot + 1 }
        var width: Int { x1 - x0 + 1 }
        var midX: Int { (x0 + x1 + 1) / 2 }
    }

    /// 某一级狗窝的尺寸
    struct Spec {
        let half: Int           // 墙从中心线往左右各几格
        let wallTop: Int        // 墙最上面一行（再往上就是屋顶）
        let slope: Int          // 屋顶每往上一行，两边各收进几个"半格"（3 = 一格半）
        let doors: [Door]
        var left: Int { DogHouseArt.cx - half }
        var right: Int { DogHouseArt.cx + half - 1 }
        var roofLeft: Int { left - DogHouseArt.overhang }
        var roofRight: Int { right + DogHouseArt.overhang }
        /// 屋顶有几行（一直收到尖上只剩两格）
        var roofRows: Int {
            var r = 0
            while roofRight - roofLeft - 2 * inset(r) >= 1 { r += 1 }
            return r
        }
        /// 屋顶第 r 行两边各收进几格
        func inset(_ r: Int) -> Int { slope * r / 2 }
        /// 画出来的最高一行（3 级还有烟囱）
        var topRow: Int { wallTop + roofRows + 1 }
    }

    /// 1 级：小木屋一个门；2 级：宽一点、红屋顶、门里有软垫；3 级：两个门的大房子、蓝屋顶、金牌子、烟囱
    static func spec(level: Int) -> Spec {
        switch DogHouseRules.clampLevel(level) {
        case 1:
            let door = Door(x0: cx - 8, x1: cx + 7, top: foot + 16, slots: 1)
            return Spec(half: 14, wallTop: foot + 20, slope: 3, doors: [door])
        case 2:
            let door = Door(x0: cx - 13, x1: cx + 12, top: foot + 17, slots: 2)
            return Spec(half: 19, wallTop: foot + 21, slope: 3, doors: [door])
        default:
            let a = Door(x0: cx - 26, x1: cx - 3, top: foot + 17, slots: 2)
            let b = Door(x0: cx + 2, x1: cx + 25, top: foot + 17, slots: 2)
            return Spec(half: 29, wallTop: foot + 22, slope: 5, doors: [a, b])
        }
    }

    /// 3 级的烟囱比屋顶尖还高一点
    static func topRow(level: Int) -> Int {
        let s = spec(level: level)
        return DogHouseRules.clampLevel(level) >= 3 ? max(s.topRow, foot + 38) : s.topRow
    }

    // MARK: - 门洞

    /// 这一格在不在门洞里（门顶两个角切掉，变成圆拱门）
    static func inHole(_ d: Door, _ x: Int, _ y: Int) -> Bool {
        guard x >= d.x0, x <= d.x1, y >= d.bottom, y <= d.top else { return false }
        let cuts: [Int] = d.width < 18 ? [3, 1] : [5, 3, 1]
        let fromTop = d.top - y
        if fromTop < cuts.count {
            let c = cuts[fromTop]
            return x >= d.x0 + c && x <= d.x1 - c
        }
        return true
    }

    /// 门里面"空着"的格子（去掉门框那一圈黑线）。暗暗的背景、软垫、狗头都只画在这里面
    static func isOpen(_ d: Door, _ x: Int, _ y: Int) -> Bool {
        y > d.bottom && inHole(d, x, y) && inHole(d, x - 1, y) && inHole(d, x + 1, y) && inHole(d, x, y + 1)
    }

    /// 狗趴在哪一行（有软垫就趴在软垫上，高一格）
    static func dogBaseY(level: Int) -> Int {
        DogHouseRules.clampLevel(level) >= 2 ? foot + 2 : foot + 1
    }

    // MARK: - 狗在哪个门

    /// 第 i 只狗（一共 n 只）住哪个门、在门里第几个位置、这个门里一共几只。
    /// 两个门的时候轮流分（两只狗就一个门一只，看起来更舒服）
    static func slot(level: Int, index i: Int, count n: Int) -> (door: Int, place: Int, together: Int) {
        let doors = spec(level: level).doors.count
        let door = i % doors
        let place = i / doors
        var together = 0
        for j in 0..<max(n, i + 1) where j % doors == door { together += 1 }
        return (door, place, together)
    }

    /// 门里只有一只就朝右；有两只就面对面（鼻子碰鼻子），右边那只朝左
    static func facesLeft(place: Int, together: Int) -> Bool {
        together >= 2 && place == 1
    }

    /// 狗头那一块有几格宽（从鼻尖往后数）
    static let headCols = 14

    /// 把一只狗（DogArtist 画好的整只狗）"塞"进门里：只切下狗头那一块（含趴着的前爪），
    /// 重新描一圈边，摆到门口，门洞外面的部分不画。
    /// 两只挤一个门：面对面趴着，鼻尖在门中间碰到一起，后脑勺藏在门框后面。
    static func peek(level: Int, door: Int, place: Int, together: Int, dog: PixelGrid) -> PixelGrid {
        var out = PixelGrid(width: canvas.w, height: canvas.h)
        let s = spec(level: level)
        guard door >= 0, door < s.doors.count, let box = dog.boundingBox else { return out }
        let d = s.doors[door]
        let left = facesLeft(place: place, together: together)
        // 朝右的狗头在画布右边，朝左的在左边
        let cutLo = left ? box.minX : box.maxX - headCols + 1
        let cutHi = cutLo + headCols - 1
        // 狗头的右边对准哪一格
        let headRight: Int
        if together >= 2 {
            headRight = left ? d.midX + headCols - 1 : d.midX - 1
        } else {
            headRight = d.x1 - 1                       // 一只的时候：鼻尖贴着门的右边
        }
        let dx = headRight - cutHi
        let dy = dogBaseY(level: level) - box.minY
        var head = Part()
        for y in box.minY...box.maxY {
            for x in cutLo...cutHi {
                let ink = dog[x, y]
                if ink != .clear { head.add(x + dx, y + dy, ink) }
            }
        }
        var tmp = PixelGrid(width: canvas.w, height: canvas.h)
        tmp.stamp(head, outline: .full)                 // 切开的地方也补上一圈黑边
        for y in d.bottom...d.top {
            for x in d.x0...d.x1 where tmp[x, y] != .clear && isOpen(d, x, y) {
                out[x, y] = tmp[x, y]
            }
        }
        return out
    }

    // MARK: - 画狗窝

    /// 屋顶用什么颜色：1 级木头，2 级红色，3 级蓝色
    private static func roofInks(_ level: Int) -> (main: Ink, seam: Ink, light: Ink) {
        switch level {
        case 1: return (.woodDark, .shelf, .wood)
        case 2: return (.heart, .yarnDark, .heartLight)
        default: return (.plastic, .plasticDark, .bubble)
        }
    }

    /// 墙上的木板：每 5 格一条缝，左边一条亮边；门框一圈浅色；屋檐下一行阴影
    private static func plankInk(_ s: Spec, _ x: Int, _ y: Int) -> Ink {
        if y == s.wallTop { return .woodDark }
        for d in s.doors {
            let near = inHole(d, x - 1, y) || inHole(d, x + 1, y) || inHole(d, x, y - 1) || inHole(d, x, y + 1)
            if near { return .woodLight }
        }
        let col = (x - s.left) % 5
        if col == 4 { return .woodDark }
        if col == 0 { return .woodLight }
        return .wood
    }

    /// 画出整个狗窝（不含狗）
    static func draw(level: Int) -> PixelGrid {
        let lv = DogHouseRules.clampLevel(level)
        let s = spec(level: lv)
        var g = PixelGrid(width: canvas.w, height: canvas.h)

        // 3 级的烟囱：先画，下半截会被屋顶盖住
        if lv >= 3 {
            var chimney = Part()
            chimney.roundRect(cx + 12, s.wallTop + 1, cx + 15, foot + 36, radius: 0) { x, y in
                (x + (y % 2) * 2) % 4 == 0 ? .yarnDark : .yarn
            }
            chimney.rect(cx + 11, foot + 37, cx + 16, foot + 37, .mouseDark)
            g.stamp(chimney, outline: .full)
        }

        // 墙：一块一块竖木板，门的地方空出来；最下面一条深色地基
        var wall = Part()
        for y in (foot + 1)...s.wallTop {
            for x in s.left...s.right {
                let hole = s.doors.contains { inHole($0, x, y) }
                if !hole { wall.add(x, y, plankInk(s, x, y)) }
            }
        }
        wall.rect(s.left + 1, foot, s.right - 1, foot, .woodDark)
        g.stamp(wall, outline: .full)

        // 门里面：暗暗的，最下面一行是地板；2 级起有粉色软垫
        for d in s.doors {
            for y in d.bottom...d.top {
                for x in d.x0...d.x1 where isOpen(d, x, y) {
                    var ink: Ink = y <= d.bottom + 1 ? .slot : .shelfDark
                    if lv >= 2 && y == foot + 2 { ink = .pink }
                    if lv >= 2 && y == foot + 3 && isOpen(d, x - 1, y) && isOpen(d, x + 1, y) { ink = .heartLight }
                    g[x, y] = ink
                }
            }
        }

        // 门上面的小牌子：2 级是骨头，3 级是金色名牌（中间一颗小爱心）
        if lv == 2 {
            var bone = Part()
            let y0 = foot + 18
            bone.rect(cx - 3, y0 + 1, cx + 2, y0 + 1, .white)
            bone.rect(cx - 5, y0, cx - 4, y0 + 2, .white)
            bone.rect(cx + 3, y0, cx + 4, y0 + 2, .white)
            g.stamp(bone, outline: .full)
            g[cx - 5, y0 + 2] = .whiteShade
            g[cx + 4, y0 + 2] = .whiteShade
        } else if lv >= 3 {
            var plate = Part()
            let y0 = foot + 18
            plate.roundRect(cx - 7, y0, cx + 6, y0 + 3, radius: 0) { x, y in
                y == y0 + 3 || x == cx - 7 ? .goldLight : .gold
            }
            g.stamp(plate, outline: .full)
            let heart: [(Int, Int)] = [(-2, 2), (1, 2), (-2, 1), (-1, 1), (0, 1), (1, 1), (-1, 0), (0, 0)]
            for (hx, hy) in heart { g[cx + hx, y0 + hy] = .heart }
        }

        // 屋顶：一排排瓦片，屋檐那一行深一点，左边斜坡亮一点
        let inks = roofInks(lv)
        var roof = Part()
        for r in 0..<s.roofRows {
            let x0 = s.roofLeft + s.inset(r)
            let x1 = s.roofRight - s.inset(r)
            let y = s.wallTop + 1 + r
            for x in x0...x1 {
                let ink: Ink
                if r == 0 {
                    ink = inks.seam
                } else if x - x0 <= 1 {
                    ink = inks.light
                } else if (x + (r % 2) * 2) % 4 == 0 {
                    ink = inks.seam
                } else {
                    ink = inks.main
                }
                roof.add(x, y, ink)
            }
        }
        g.stamp(roof, outline: .full)
        return g
    }
}
