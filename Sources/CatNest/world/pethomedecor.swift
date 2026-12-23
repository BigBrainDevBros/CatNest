import Foundation

// 小家升级以后的样子（2 级、3 级）和全屏小屋里的内部布置。
// 都画在原来的画布里，不加宽：升级不占更多地方。

extension PetHomeArt {
    /// 一串小彩灯：从 x0 到 x1，挂在 y 这一行，中间垂下来一点
    private static func lights(_ g: inout PixelGrid, _ x0: Int, _ x1: Int, y: Int, sag: Int = 2) {
        let inks: [Ink] = [.gold, .heart, .leaf, .fishBlue]
        var n = 0
        for x in x0...x1 {
            let t = Double((x - x0) % 12) / 12
            let yy = y - Int((sin(t * .pi) * Double(sag)).rounded())
            if x % 3 == 0 {
                g[x, yy] = inks[n % inks.count]
                g[x, yy - 1] = inks[n % inks.count]
                n += 1
            } else {
                g[x, yy] = .woodDark
            }
        }
    }

    /// 一颗小金星，中心在 (x, y)
    private static func star(_ g: inout PixelGrid, _ x: Int, _ y: Int) {
        for d in -2...2 { g[x + d, y] = .gold; g[x, y + d] = .gold }
        for (dx, dy) in [(-1, 1), (1, 1), (-1, -1), (1, -1)] { g[x + dx, y + dy] = .gold }
        g[x, y] = .goldLight
    }

    /// 一个小画框
    private static func picture(_ g: inout PixelGrid, _ x: Int, _ y: Int, w: Int = 7, h: Int = 6, ink: Ink) {
        for j in 0..<h {
            for i in 0..<w {
                let edge = i == 0 || j == 0 || i == w - 1 || j == h - 1
                g[x + i, y + j] = edge ? .goldDark : (j < h / 2 ? ink : .skyLight)
            }
        }
    }

    // MARK: - 升级

    static func decorate(_ kind: PetHomeKind, level: Int, _ g: inout PixelGrid) {
        let c = center(kind), top = level >= 3
        switch kind {
        case .catHouse:                     // 2 级：屋檐下彩灯；3 级：门牌换成金星，垫子镶金边
            lights(&g, c - 15, c + 14, y: foot + 22)
            if top {
                star(&g, c - 1, foot + 19)
                for x in catDoor.x0...catDoor.x1 where inCatDoor(x, foot + 1) { g[x, foot + 1] = .gold }
            }
        case .terrarium:                    // 2 级：小仙人掌开花；3 级：加热灯
            for y in (foot + 4)...(foot + 11) { g[c + 5, y] = .leafDark; g[c + 6, y] = .leaf }
            g[c + 7, foot + 8] = .leaf; g[c + 8, foot + 8] = .leaf; g[c + 8, foot + 9] = .leaf
            g[c + 4, foot + 6] = .leaf; g[c + 3, foot + 6] = .leaf; g[c + 3, foot + 7] = .leaf
            g[c + 5, foot + 12] = .pink; g[c + 6, foot + 12] = .heart
            if top {
                for y in 0..<4 { for x in (-2 - y)...(1 + y) { g[c + x, glassTop - y] = y == 3 ? .goldLight : .heart } }
                for x in stride(from: tankLeft, through: tankRight, by: 3) { g[x, glassTop + 1] = .gold }
            }
        case .birdPerch:                    // 2 级：笼子腰上缠花；3 级：金底盘、笼顶一颗星
            for (i, x) in stride(from: c - 15, through: c + 13, by: 5).enumerated() {
                g[x, foot + 22] = i % 2 == 0 ? .flowerP : .flowerY
                g[x + 1, foot + 22] = i % 2 == 0 ? .flowerP : .flowerY
                g[x, foot + 21] = .leaf
                g[x + 2, foot + 22] = .leaf
            }
            if top {
                for x in (c - 18)...(c + 17) { g[x, foot + 2] = .gold; g[x, foot + 3] = .goldLight }
                star(&g, c - 1, foot + 31)
            }
        case .hamsterCage:                  // 2 级：笼顶彩灯；3 级：金色跑轮
            lights(&g, c - 17, c + 16, y: foot + 23, sag: 1)
            if top {
                for y in 0..<g.height { for x in 0..<g.width where g[x, y] == .yarn { g[x, y] = .gold } }
            }
        case .dogBed:                       // 2 级：靠背上的爪印；3 级：金边和两颗星
            for dx in [-12, 0, 12] {
                let x = c + dx
                for (i, j) in [(0, 0), (1, 0), (-1, 2), (0, 3), (1, 3), (2, 2)] { g[x + i, foot + 8 + j] = .white }
            }
            if top { for x in (c - 19)...(c + 18) { g[x, foot + 3] = .gold } }
        case .tigerDen:                     // 2 级：洞口两盏灯笼；3 级：石头上刻一颗金星、洞口挂花
            for s in [-27, 26] {
                let x = c + s
                for y in (foot + 13)...(foot + 17) { for d in -1...1 { g[x + d, y] = d == 0 ? .goldLight : .fishOrange } }
                for d in -1...1 { g[x + d, foot + 18] = .outline; g[x + d, foot + 12] = .outline }
            }
            if top {
                star(&g, c, foot + 31)
                for dx in stride(from: -20, through: 20, by: 8) {
                    let y = foot + Int(27 * (1 - Double(dx * dx) / 576).squareRoot())
                    g[c + dx, y] = .flowerP; g[c + dx + 1, y] = .flowerY; g[c + dx, y - 1] = .flowerW
                }
            }
        case .playhouse, .branch1, .branch2, .branch3:      // 树枝不升级；房子本身就按级数画（见 PlayhouseArt.swift）
            break
        }
    }

    // MARK: - 全屏小屋里的内部布置

    static func furnish(_ kind: PetHomeKind, _ g: inout PixelGrid) {
        let c = center(kind)
        switch kind {
        case .catHouse:                     // 门里亮着灯：暖色的墙、一幅小画、一盏吊灯
            for y in (foot + 4)...catDoor.top {
                for x in catDoor.x0...catDoor.x1 where inCatDoor(x, y) { g[x, y] = (x + y) % 6 == 0 ? .cardboard : .cardboardLight }
            }
            picture(&g, c - 9, foot + 8, w: 6, h: 5, ink: .fishOrange)
            g[c + 5, foot + 15] = .woodDark; g[c + 5, foot + 14] = .woodDark
            for d in 0..<3 { for x in (-d)...d { g[c + 5 + x, foot + 13 - d] = d == 2 ? .goldLight : .gold } }
        case .terrarium:                    // 玻璃后面一幅沙漠风景
            for y in (foot + 4)...(glassTop - 1) {
                for x in (tankLeft + 1)...(tankRight - 1) where g[x, y] == .skyLight {
                    let dune = 7 + Int((sin(Double(x) / 5) * 2.5).rounded())
                    if y - foot < dune { g[x, y] = .sisal } else if (x - c - 9) * (x - c - 9) + (y - foot - 18) * (y - foot - 18) <= 8 { g[x, y] = .gold }
                }
            }
        case .birdPerch:                    // 笼子里挂一面小镜子和一个铃铛
            var mirror = Part()
            mirror.ellipse(cx: Double(c - 9), cy: Double(foot + 27), rx: 2.6, ry: 2.6) { x, y in x + y > c + foot + 18 ? .white : .bubble }
            g.stamp(mirror, outline: .full)
            var bell = Part()
            bell.ellipse(cx: Double(c + 8), cy: Double(foot + 27), rx: 1.8, ry: 1.8) { x, _ in x <= c + 7 ? .goldLight : .gold }
            g.stamp(bell, outline: .full)
        case .hamsterCage:                  // 左边一间小木屋
            var hut = Part()
            for y in 0..<8 { for x in 0..<9 { hut.add(c - 15 + x, foot + beddingRows + y, y % 3 == 2 ? .woodDark : .woodLight) } }
            for k in 0..<4 { hut.rect(c - 16 + k, foot + beddingRows + 8 + k, c - 6 - k, foot + beddingRows + 8 + k, .heart) }
            g.stamp(hut, outline: .full)
            for y in 0..<5 { for x in 3...5 { g[c - 15 + x, foot + beddingRows + y] = .shelfDark } }
        case .dogBed:                       // 一床格子毯子
            for y in (foot + 4)...(foot + 6) { for x in (c - 13)...(c + 12) { g[x, y] = (x / 3 + y) % 2 == 0 ? .heart : .furCream } }
        case .tigerDen:                     // 洞里点着火把，墙上有手印画
            for s in [-15, 14] {
                let x = c + s
                for y in (foot + 9)...(foot + 12) { g[x, y] = .wood }
                g[x, foot + 13] = .fishOrange; g[x - 1, foot + 14] = .fishOrange; g[x + 1, foot + 14] = .fishOrange
                g[x, foot + 14] = .goldLight; g[x, foot + 15] = .gold; g[x, foot + 16] = .fishOrange
            }
            for (dx, ink) in [(-6, Ink.fishOrange), (3, .sisal)] {
                for (i, j) in [(0, 0), (1, 0), (2, 0), (0, 1), (2, 1), (1, 1), (0, 3), (2, 3), (1, 4)] { g[c + dx + i, foot + 17 + j] = ink }
            }
        case .playhouse:                    // 二楼挂画、小吊灯，一楼一个小书架
            picture(&g, c - 24, playFloor + 12, ink: .leaf)
            picture(&g, c + 1, foot + 14, w: 8, h: 7, ink: .fishOrange)
            var shelf = Part()
            shelf.rect(c - 18, foot + 11, c - 5, foot + 11, .woodDark)
            for (i, ink) in [Ink.heart, .fishBlue, .gold, .leaf, .feather2, .heart].enumerated() {
                shelf.rect(c - 17 + i * 2, foot + 12, c - 17 + i * 2, foot + 15 + i % 2, ink)
            }
            g.stamp(shelf, outline: .full)
        case .branch1, .branch2, .branch3: break
        }
    }
}
