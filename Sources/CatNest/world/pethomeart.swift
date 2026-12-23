#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// 小家：每种宠物都有一个自己待的地方，家里有这种宠物就送。游乐屋大家都能进，要在商店里买
enum PetHomeKind: String, Codable, CaseIterable {
    case catHouse
    case terrarium
    case birdPerch      // 小鸟的吊笼（以前是地上的站架，存档里的名字没改）
    case hamsterCage
    case dogBed         // 狗垫：狗窝住不下的狗睡这里
    case tigerDen       // 老虎窝：一个铺着草的小山洞
    case playhouse      // 游乐屋（见 Playhouse.swift）
    case branch1, branch2, branch3      // 从屏幕顶上垂下来的树枝：第一根养鸟就送，后两根在商店里买

    static let branches: [PetHomeKind] = [.branch1, .branch2, .branch3]
    var isBranch: Bool { Self.branches.contains(self) }
    /// 从屏幕顶上挂下来的，不占地面
    var hangs: Bool { self == .birdPerch || isBranch }
}

/// 小家的存档：你把它拖到了哪里（nil = 默认位置）
struct PetHomeState: Codable, Equatable {
    var offsetX: Double? = nil
    var level: Int? = nil       // 升到几级（nil = 1 级；游乐屋 nil = 还没买）
}

/// 小家的规则：纯计算，方便写测试
enum PetHomeRules {
    /// 家里有没有这种宠物（有才摆出来）
    static func wanted(_ kind: PetHomeKind, cats: Int, snakes: Int, birds: Int = 0, hamsters: Int = 0,
                       dogs: Int = 0, dogHouseFits: Int = 0, tigers: Int = 0, playhouseLevel: Int = 0, bought: Bool = false) -> Bool {
        switch kind {
        case .catHouse: return cats > 0
        case .terrarium: return snakes > 0
        case .birdPerch: return birds > 0
        case .hamsterCage: return hamsters > 0
        case .dogBed: return dogs > dogHouseFits        // 狗窝都住得下就不用狗垫了，省地方
        case .tigerDen: return tigers > 0
        case .playhouse: return playhouseLevel > 0
        case .branch1: return birds > 0
        case .branch2, .branch3: return bought
        }
    }

    static let maxLevel = 3
    static func clampLevel(_ n: Int) -> Int { min(max(n, 1), maxLevel) }

    /// 下一级多少钱。level = 现在几级（0 = 还没有，只有游乐屋会这样）；满级 = nil
    static func nextPrice(_ kind: PetHomeKind, level: Int) -> Int? {
        let prices: [Int] = kind == .playhouse ? [300, 220, 320] : [0, 120, 200]
        return level < 0 || level >= maxLevel || kind.isBranch ? nil : prices[level]
    }

    /// 下一根树枝多少钱。owned = 已经有几根（第一根免费）；3 根都有了 = nil
    static func branchPrice(owned: Int) -> Int? {
        switch owned {
        case ..<2: return 100
        case 2: return 150
        default: return nil
        }
    }

    /// 在升级过的小家里睡一觉，心情多好一点
    static func comfort(level: Int) -> Double { Double(clampLevel(level) - 1) * 0.04 }

    /// 睡觉的位置被占了没有：别的宠物已经睡在床上（离床中心不到 tolerance）
    static func bedTaken(bedX: Double, sleepersX: [Double], tolerance: Double) -> Bool {
        sleepersX.contains { abs($0 - bedX) < tolerance }
    }
}

/// 小家的样子。坐标单位是像素格，原点在画布左下角，和别的家具一样
enum PetHomeArt {
    static let canvas = (w: 48, h: 38)
    /// 画布上第几格的左边线对准 pos.x（正中间）
    static let cx = 24
    static let foot = ToyArtist.foot

    /// 每种小家的画布多大、中心线在第几格（老虎窝和游乐屋大一些）
    static func size(_ kind: PetHomeKind) -> (w: Int, h: Int) {
        switch kind {
        case .tigerDen: return (68, 44)
        case .playhouse: return (84, 76)
        case .birdPerch: return (48, 62)
        case .branch1, .branch2, .branch3: return (60, 50)
        default: return canvas
        }
    }
    static func center(_ kind: PetHomeKind) -> Int { size(kind).w / 2 }

    /// 从中心线往左右各占几格（不含描边）
    static func half(_ kind: PetHomeKind) -> Int {
        switch kind {
        case .catHouse: return 19       // 屋檐
        case .terrarium: return 20
        case .birdPerch: return 19
        case .hamsterCage: return 19
        case .dogBed: return 21
        case .tigerDen: return 31
        case .playhouse: return 40
        case .branch1, .branch2, .branch3: return 28
        }
    }

    /// 画出来的最高一行
    static func topRow(_ kind: PetHomeKind) -> Int {
        switch kind {
        case .catHouse: return foot + 35
        case .terrarium: return foot + 27
        case .birdPerch: return foot + 57
        case .branch1, .branch2, .branch3: return foot + 46
        case .hamsterCage: return foot + 30
        case .dogBed: return foot + 14
        case .tigerDen: return foot + 38
        case .playhouse: return foot + 71
        }
    }

    /// spin：仓鼠跑轮转到第几帧（别的小家不看它）。level：几级。furnished：在全屏小屋里，里面布置起来
    static func draw(_ kind: PetHomeKind, spin: Int = 0, level: Int = 1, furnished: Bool = false) -> PixelGrid {
        var g = base(kind, spin: spin, level: level)
        if furnished { furnish(kind, &g) }
        if level >= 2 { decorate(kind, level: level, &g) }
        return g
    }

    private static func base(_ kind: PetHomeKind, spin: Int, level: Int) -> PixelGrid {
        switch kind {
        case .catHouse: return drawCatHouse()
        case .terrarium: return drawTerrarium()
        case .birdPerch: return drawBirdCage()
        case .hamsterCage: return drawHamsterCage(spin: spin)
        case .dogBed: return drawDogBed()
        case .tigerDen: return drawTigerDen()
        case .playhouse: return drawPlayhouse(level: level)
        case .branch1, .branch2, .branch3: return drawBranch(kind)
        }
    }

    // MARK: - 猫的小房子

    /// 门洞：拱形，左右各留几格墙
    static let catDoor = (x0: cx - 12, x1: cx + 11, top: foot + 16)

    /// 拱形门洞里（上面两个角切圆）
    static func inCatDoor(_ x: Int, _ y: Int) -> Bool {
        let d = catDoor
        guard x >= d.x0, x <= d.x1, y > foot, y <= d.top else { return false }
        let fromSide = min(x - d.x0, d.x1 - x)
        let fromTop = d.top - y
        // 越往上越窄：最上面 4 行切掉角
        if fromTop < 4 { return fromSide >= 4 - fromTop }
        return true
    }

    private static func drawCatHouse() -> PixelGrid {
        var g = PixelGrid(width: canvas.w, height: canvas.h)
        let left = cx - 16, right = cx + 15, wallTop = foot + 22

        // 墙：横着的木板，每隔一条亮一点；门洞空出来
        var wall = Part()
        for y in (foot + 1)...wallTop {
            for x in left...right where !inCatDoor(x, y) {
                let band = ((y - foot - 1) / 3) % 2
                let ink: Ink = (y - foot - 1) % 3 == 2 ? .woodDark : (band == 0 ? .wood : .woodLight)
                wall.add(x, y, ink)
            }
        }
        wall.rect(left, foot, right, foot, .woodDark)
        g.stamp(wall, outline: .full)

        // 门里：暗暗的，下面一个软垫（猫睡在这里）
        for y in (foot + 1)...catDoor.top {
            for x in catDoor.x0...catDoor.x1 where inCatDoor(x, y) {
                var ink: Ink = .shelfDark
                if y <= foot + 2 { ink = .pink }
                if y == foot + 3 && inCatDoor(x - 2, y) && inCatDoor(x + 2, y) { ink = .heartLight }
                g[x, y] = ink
            }
        }

        // 门上一条小鱼的牌子
        var sign = Part()
        let sy = foot + 19
        sign.rect(cx - 4, sy, cx + 2, sy + 1, .fishBlue)
        sign.rect(cx + 3, sy - 1, cx + 4, sy + 2, .fishBlue)
        g.stamp(sign, outline: .full)
        g[cx - 3, sy + 1] = .outline            // 鱼眼睛

        // 屋顶：两边斜下来的布顶，屋檐那行深一点；尖上一个小毛球
        var roof = Part()
        let roofLeft = cx - half(.catHouse), roofRight = cx + half(.catHouse) - 1
        var r = 0
        while true {
            let x0 = roofLeft + r * 2, x1 = roofRight - r * 2
            if x1 - x0 < 1 { break }
            let y = wallTop + 1 + r
            for x in x0...x1 {
                let ink: Ink = r == 0 ? .clothDark : ((x + r) % 4 == 0 ? .clothDark : .cloth)
                roof.add(x, y, ink)
            }
            r += 1
        }
        g.stamp(roof, outline: .full)
        var pom = Part()
        pom.ellipse(cx: Double(cx) - 0.5, cy: Double(wallTop + r + 1), rx: 1.6, ry: 1.6) { _, _ in .yarn }
        g.stamp(pom, outline: .full)
        return g
    }

    // MARK: - 蛇的玻璃饲养箱

    static let tankLeft = cx - 19
    static let tankRight = cx + 18
    static let glassTop = foot + 24

    private static func drawTerrarium() -> PixelGrid {
        var g = PixelGrid(width: canvas.w, height: canvas.h)
        let l = tankLeft, rgt = tankRight

        // 外框 + 玻璃（整块一起描边）
        var box = Part()
        for y in foot...(glassTop + 2) {
            for x in l...rgt {
                var ink: Ink = .skyLight
                if y == foot || x == l || x == rgt { ink = .plasticDark }       // 底边和两边的框
                if y > glassTop { ink = (x + y) % 2 == 0 ? .plasticDark : .plastic }   // 网盖
                box.add(x, y, ink)
            }
        }
        g.stamp(box, outline: .full)

        // 里面：沙子、一块石头、一根树枝、一丛草
        for y in (foot + 1)...(foot + 3) {
            for x in (l + 1)...(rgt - 1) {
                g[x, y] = (x * 3 + y) % 5 == 0 ? .cardboard : .cardboardLight
            }
        }
        var rock = Part()
        rock.ellipse(cx: Double(rgt - 6), cy: Double(foot + 5), rx: 3.4, ry: 2.2) { x, y in
            y > foot + 5 && x < rgt - 6 ? .mouseGray : .mouseDark
        }
        g.stamp(rock, outline: .silhouette)
        var branch = Part()
        branch.line(l + 3, foot + 4, l + 15, foot + 14, .trunk)
        branch.line(l + 4, foot + 4, l + 16, foot + 14, .trunkDark)
        branch.line(l + 11, foot + 11, l + 13, foot + 17, .trunk)
        g.stamp(branch, outline: .silhouette)
        for (i, h) in [9, 13, 7, 11].enumerated() {
            let x = l + 2 + i
            for y in (foot + 4)...(foot + 3 + h) { g[x, y] = (y + i) % 3 == 0 ? .leafDark : .leaf }
        }

        // 玻璃上的反光：两道斜线
        for k in 0..<6 {
            g[rgt - 10 + k, glassTop - 3 - k] = .white
            g[rgt - 7 + k, glassTop - 3 - k] = .white
        }
        return g
    }

    // MARK: - 小鸟的吊笼（从屏幕顶上挂下来）

    /// 笼子里栖木最上面那一行：小鸟的脚踩在它上面一行
    static let perchRow = foot + 9
    /// 笼子圆顶的最上面
    static let cageTop = foot + 38

    /// 笼子在第 y 行有多宽（从中心线往外几格）：下面直，上面是圆顶
    static func cageHalf(_ y: Int) -> Int {
        let straight = foot + 22
        guard y > straight else { return 17 }
        let t = Double(y - straight) / Double(cageTop - straight)
        return max(1, Int((17 * (1 - t * t).squareRoot()).rounded()))
    }

    private static func drawBirdCage() -> PixelGrid {
        let size = size(.birdPerch)
        var g = PixelGrid(width: size.w, height: size.h)
        // 吊绳和笼顶的环
        var rope = Part()
        for y in (cageTop + 4)...(foot + 57) { rope.add(cx - 1, y, y % 3 == 0 ? .sisalDark : .sisal) }
        g.stamp(rope, outline: .silhouette)
        var ring = Part()
        for (x, y) in [(-2, 2), (-2, 3), (-1, 4), (0, 4), (1, 3), (1, 2), (-1, 1), (0, 1)] { ring.add(cx + x, cageTop + y, .goldDark) }
        g.stamp(ring, outline: .full)
        // 笼子：里面透着浅浅的天色，外面一圈金边
        var cage = Part()
        for y in (foot + 4)...cageTop {
            let h = cageHalf(y)
            for x in (cx - h)...(cx + h - 1) {
                let edge = x == cx - h || x == cx + h - 1 || y == cageTop || abs(x - cx) > cageHalf(y + 1)
                cage.add(x, y, edge ? .goldDark : .skyLight)
            }
        }
        g.stamp(cage, outline: .full)
        // 细栏杆，越往上越往中间收
        for k in [-12, -6, 0, 6, 11] {
            for y in (foot + 4)..<cageTop {
                let x = cx + Int((Double(k) * Double(cageHalf(y)) / 17).rounded())
                g[x, y] = .cloudShade
            }
        }
        for x in (cx - 16)...(cx + 15) { g[x, foot + 22] = .goldDark }
        // 底盘，撒着谷子
        var tray = Part()
        tray.rect(cx - 16, foot, cx + 15, foot, .woodDark)
        tray.rect(cx - 18, foot + 1, cx + 17, foot + 2, .wood)
        tray.rect(cx - 18, foot + 3, cx + 17, foot + 3, .woodLight)
        g.stamp(tray, outline: .full)
        for x in stride(from: cx - 14, through: cx + 13, by: 4) { g[x, foot + 3] = .goldLight }
        // 栖木
        for x in (cx - 16)...(cx + 15) {
            g[x, perchRow] = (x * 5) % 7 == 0 ? .trunkDark : .trunk
            g[x, perchRow - 1] = .trunkDark
        }
        return g
    }

    // MARK: - 从屏幕顶上垂下来的树枝

    /// 横着的那一段最上面一行：小鸟站在它上面
    static let branchRow = foot + 13
    /// 小鸟能站的地方（从中心线往右几格）。同一种朝向的树枝左右翻过来
    static func branchSpot(_ kind: PetHomeKind, _ i: Int) -> Int {
        let x = i == 0 ? -4 : 12
        return kind == .branch2 ? -x : x
    }

    private static func leafCluster(_ g: inout PixelGrid, _ x: Int, _ y: Int, _ rx: Double, _ ry: Double) {
        var p = Part()
        p.ellipse(cx: Double(x), cy: Double(y), rx: rx, ry: ry) { a, b in (a * 3 + b * 5) % 7 < 2 || b < y - 1 ? .leafDark : .leaf }
        g.stamp(p, outline: .full)
    }

    private static func drawBranch(_ kind: PetHomeKind) -> PixelGrid {
        let size = size(kind), c = center(kind), top = foot + 45
        var g = PixelGrid(width: size.w, height: size.h)
        // 主枝：从顶上往下长，在左边拐弯，往右伸出去
        var wood = Part()
        func limb(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ thick: Int) {
            for d in 0..<thick { wood.line(x0 + d, y0, x1 + d, y1, d == thick - 1 ? .trunkDark : .trunk) }
        }
        limb(c - 14, top, c - 18, foot + 28, 4)
        limb(c - 18, foot + 28, c - 14, foot + 13, 3)
        for x in (c - 13)...(c + 22) {
            wood.add(x, branchRow, (x * 5) % 7 == 0 ? .trunkDark : .trunk)
            wood.add(x, branchRow - 1, x < c + 12 ? .trunk : .trunkDark)
            if x < c + 6 { wood.add(x, branchRow - 2, .trunkDark) }
        }
        // 往下垂的小枝
        wood.line(c - 6, branchRow - 2, c - 8, foot + 4, .trunkDark)
        wood.line(c + 8, branchRow - 2, c + 10, foot + 5, .trunkDark)
        g.stamp(wood, outline: .full)
        // 叶子：顶上一大丛，拐弯处、枝头和下垂的小枝上各一丛
        leafCluster(&g, c - 21, top - 3, 5.2, 3.4)
        leafCluster(&g, c - 6, top - 2, 6.2, 3.6)
        leafCluster(&g, c - 21, foot + 25, 3.6, 2.8)
        leafCluster(&g, c + 22, branchRow, 3.6, 3.0)
        leafCluster(&g, c - 8, foot + 4, 3.8, 2.8)
        leafCluster(&g, c + 10, foot + 5, 3.4, 2.6)
        // 三根各有各的点缀：红果子、粉花、松果似的金果
        let ink: Ink = kind == .branch1 ? .heart : (kind == .branch2 ? .flowerP : .gold)
        for (x, y) in [(c - 9, foot + 4), (c - 6, foot + 3), (c + 10, foot + 6), (c + 22, branchRow - 1), (c - 22, foot + 25), (c - 5, top - 3), (c - 22, top - 4)] {
            g[x, y] = ink
            g[x + 1, y] = ink
        }
        if kind == .branch2 { g.flipHorizontally() }
        return g
    }

    // MARK: - 仓鼠的笼子

    /// 木屑有几行厚：仓鼠踩在它上面
    static let beddingRows = 4
    /// 跑轮：中心和半径
    static let wheel = (x: cx + 6, y: foot + 14, r: 10)

    private static func drawHamsterCage(spin: Int) -> PixelGrid {
        var g = PixelGrid(width: canvas.w, height: canvas.h)
        let l = cx - 18, rgt = cx + 17, top = foot + 26
        // 顶上的提手
        var handle = Part()
        handle.rect(cx - 4, top + 3, cx + 3, top + 3, .plasticDark)
        handle.rect(cx - 5, top + 2, cx - 4, top + 2, .plasticDark)
        handle.rect(cx + 3, top + 2, cx + 4, top + 2, .plasticDark)
        g.stamp(handle, outline: .full)
        // 底盘 + 透明的笼身 + 顶盖
        var box = Part()
        for y in foot...top {
            for x in l...rgt {
                var ink: Ink = .skyLight
                if y <= foot + 3 { ink = y == foot ? .clothDark : .cloth }
                if y >= top - 1 { ink = y == top ? .cloth : .clothDark }
                box.add(x, y, ink)
            }
        }
        g.stamp(box, outline: .full)
        // 栏杆：细细的，隔得开，看得清里面
        for x in stride(from: l + 2, through: rgt - 2, by: 6) {
            for y in (foot + 4)...(top - 2) { g[x, y] = .cloudShade }
        }
        // 木屑
        for x in (l + 1)...(rgt - 1) {
            for y in (foot + 2)...(foot + beddingRows - 1) { g[x, y] = (x * 3 + y * 5) % 7 < 2 ? .cardboard : .cardboardLight }
        }
        // 跑轮：一圈边 + 会转的辐条
        let w = wheel
        for y in (w.y - w.r)...(w.y + w.r) {
            for x in (w.x - w.r)...(w.x + w.r) {
                let d = (Double((x - w.x) * (x - w.x) + (y - w.y) * (y - w.y))).squareRoot()
                if d <= Double(w.r) + 0.3 && d > Double(w.r) - 1.0 { g[x, y] = .yarn }
            }
        }
        for k in 0..<3 {
            let a = (Double(k) + Double(spin % 4) / 4) * Double.pi / 3
            for i in -(w.r - 2)...(w.r - 2) {
                g[w.x + Int((cos(a) * Double(i)).rounded()), w.y + Int((sin(a) * Double(i)).rounded())] = .yarnLight
            }
        }
        g[w.x, w.y] = .yarnDark
        // 左上角的水瓶
        var bottle = Part()
        bottle.rect(l + 3, foot + 15, l + 6, foot + 21, .bubble)
        bottle.rect(l + 3, foot + 22, l + 6, foot + 22, .fishBlue)
        g.stamp(bottle, outline: .full)
        g[l + 6, foot + 13] = .mouseGray
        return g
    }
}
