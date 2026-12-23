#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// 小家：每种宠物都有一个自己待的地方，家里有这种宠物就送。游乐屋大家都能进，要在商店里买
enum PetHomeKind: String, Codable, CaseIterable {
    case catHouse
    case terrarium
    case birdPerch
    case hamsterCage
    case dogBed         // 狗垫：狗窝住不下的狗睡这里
    case tigerDen       // 老虎窝：一个铺着草的小山洞
    case playhouse      // 游乐屋（见 Playhouse.swift）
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
                       dogs: Int = 0, dogHouseFits: Int = 0, tigers: Int = 0, playhouseLevel: Int = 0) -> Bool {
        switch kind {
        case .catHouse: return cats > 0
        case .terrarium: return snakes > 0
        case .birdPerch: return birds > 0
        case .hamsterCage: return hamsters > 0
        case .dogBed: return dogs > dogHouseFits        // 狗窝都住得下就不用狗垫了，省地方
        case .tigerDen: return tigers > 0
        case .playhouse: return playhouseLevel > 0
        }
    }

    static let maxLevel = 3
    static func clampLevel(_ n: Int) -> Int { min(max(n, 1), maxLevel) }

    /// 下一级多少钱。level = 现在几级（0 = 还没有，只有游乐屋会这样）；满级 = nil
    static func nextPrice(_ kind: PetHomeKind, level: Int) -> Int? {
        let prices: [Int] = kind == .playhouse ? [300, 220, 320] : [0, 120, 200]
        return level < 0 || level >= maxLevel ? nil : prices[level]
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
        default: return canvas
        }
    }
    static func center(_ kind: PetHomeKind) -> Int { size(kind).w / 2 }

    /// 从中心线往左右各占几格（不含描边）
    static func half(_ kind: PetHomeKind) -> Int {
        switch kind {
        case .catHouse: return 19       // 屋檐
        case .terrarium: return 20
        case .birdPerch: return 16
        case .hamsterCage: return 19
        case .dogBed: return 21
        case .tigerDen: return 31
        case .playhouse: return 40
        }
    }

    /// 画出来的最高一行
    static func topRow(_ kind: PetHomeKind) -> Int {
        switch kind {
        case .catHouse: return foot + 35
        case .terrarium: return foot + 27
        case .birdPerch: return perchRow + 1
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
        case .birdPerch: return drawBirdPerch()
        case .hamsterCage: return drawHamsterCage(spin: spin)
        case .dogBed: return drawDogBed()
        case .tigerDen: return drawTigerDen()
        case .playhouse: return drawPlayhouse(level: level)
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

    // MARK: - 小鸟的站架

    /// 横杆最上面那一行：小鸟的脚踩在它上面一行
    static let perchRow = foot + 30

    private static func drawBirdPerch() -> PixelGrid {
        var g = PixelGrid(width: canvas.w, height: canvas.h)
        // 底座：一个浅盘子，里面撒着谷子
        var tray = Part()
        tray.rect(cx - 12, foot, cx + 11, foot, .woodDark)
        tray.rect(cx - 13, foot + 1, cx + 12, foot + 2, .wood)
        tray.rect(cx - 13, foot + 3, cx + 12, foot + 3, .woodLight)
        g.stamp(tray, outline: .full)
        for x in stride(from: cx - 10, through: cx + 9, by: 3) { g[x, foot + 3] = .goldLight }
        // 立柱
        var pole = Part()
        for y in (foot + 5)...(perchRow - 2) {
            pole.add(cx - 1, y, .woodLight)
            pole.add(cx, y, y % 6 == 0 ? .woodDark : .wood)
        }
        g.stamp(pole, outline: .silhouette)
        // 挂在横杆下面的小铃铛和一串叶子
        var bell = Part()
        bell.line(cx + 10, perchRow - 5, cx + 10, perchRow - 2, .sisalDark)
        bell.ellipse(cx: Double(cx + 10), cy: Double(perchRow - 7), rx: 1.8, ry: 1.8) { x, _ in x <= cx + 9 ? .goldLight : .gold }
        g.stamp(bell, outline: .full)
        var leaves = Part()
        for i in 0..<8 { leaves.add(cx - 10 + i % 2, perchRow - 2 - i, i % 3 == 0 ? .leafDark : .leaf) }
        g.stamp(leaves, outline: .full)
        // 横杆：一根树枝
        var bar = Part()
        for x in (cx - 15)...(cx + 14) {
            bar.add(x, perchRow, (x * 5) % 7 == 0 ? .trunkDark : .trunk)
            bar.add(x, perchRow - 1, .trunkDark)
        }
        g.stamp(bar, outline: .full)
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
