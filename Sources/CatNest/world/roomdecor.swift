import Foundation

/// 全屏小屋里的装饰：在商店里买，菜单里可以收起来 / 摆出来。
/// 都画在墙边、宠物后面，不占地上的位置
enum RoomDecor: String, CaseIterable {
    case fireplace, bookshelf, gallery, christmasTree, stringLights

    var displayName: String {
        switch self {
        case .fireplace: return L10n.tr("Fireplace", "壁炉", "壁爐")
        case .bookshelf: return L10n.tr("Bookshelf", "书架", "書架")
        case .gallery: return L10n.tr("Picture Wall", "照片墙", "照片牆")
        case .christmasTree: return L10n.tr("Christmas Tree", "圣诞树", "聖誕樹")
        case .stringLights: return L10n.tr("String Lights", "小彩灯", "小彩燈")
        }
    }

    var price: Int {
        switch self {
        case .fireplace: return 160
        case .bookshelf: return 120
        case .gallery: return 80
        case .christmasTree: return 150
        case .stringLights: return 60
        }
    }

    /// 自己会发光：夜里屋子暗下来，它还是亮的
    var glows: Bool { self == .fireplace || self == .christmasTree || self == .stringLights }

    /// 该摆出来的：买了，而且没有收起来。存档里不认识的名字跳过
    static func shown(owned: [String]?, hidden: [String]?) -> Set<RoomDecor> {
        Set((owned ?? []).compactMap(RoomDecor.init)).subtracting((hidden ?? []).compactMap(RoomDecor.init))
    }

    func draw() -> PixelGrid {
        switch self {
        case .fireplace: return Self.drawFireplace()
        case .bookshelf: return Self.drawBookshelf()
        case .gallery: return Self.drawGallery()
        case .christmasTree: return Self.drawTree()
        case .stringLights: return Self.drawLights()
        }
    }

    private static func drawFireplace() -> PixelGrid {
        var g = PixelGrid(width: 20, height: 24)
        var brick = Part()
        for y in 1...17 {
            for x in 2...17 {
                let seam = y % 4 == 1 || (x + (y / 4) * 3) % 6 == 0
                brick.add(x, y, seam ? .cloudShade : .mouseGray)
            }
        }
        g.stamp(brick, outline: .full)
        for y in 1...11 { for x in 5...14 where !(y == 11 && (x == 5 || x == 14)) { g[x, y] = .shelfDark } }
        g[6, 2] = .woodDark
        for x in 6...13 { g[x, 1] = .wood; if x > 6, x < 13 { g[x, 2] = .woodLight } }
        for (x, top) in [(7, 5), (8, 7), (9, 9), (10, 8), (11, 6), (12, 4)] { for y in 3...top { g[x, y] = y > top - 2 ? .fishOrange : (y > 4 ? .gold : .goldLight) } }
        var mantel = Part()
        mantel.rect(1, 18, 18, 19, .wood)
        g.stamp(mantel, outline: .full)
        for (x, ink) in [(4, Ink.heart), (9, .leaf), (14, .heart)] {        // 挂着的小袜子
            for y in 14...17 { g[x, y] = y == 17 ? .white : ink }
            g[x + 1, 14] = ink; g[x + 1, 17] = .white
        }
        g[5, 21] = .white; g[5, 22] = .goldLight; g[14, 21] = .white; g[14, 22] = .goldLight       // 蜡烛
        return g
    }

    private static func drawBookshelf() -> PixelGrid {
        var g = PixelGrid(width: 21, height: 34)
        var frame = Part()
        frame.rect(1, 1, 19, 32, .wood)
        g.stamp(frame, outline: .full)
        let inks: [Ink] = [.heart, .fishBlue, .gold, .leaf, .feather2, .fishOrange, .pink, .leafDark]
        for (row, y) in [3, 11, 19, 26].enumerated() {
            let h = row == 3 ? 5 : 6
            for yy in y..<(y + h) { for x in 3...17 { g[x, yy] = .shelfDark } }
            var x = 3, n = row * 3
            while x <= 17 {
                if (n + row) % 6 == 5 { x += 2; n += 1; continue }              // 空一格
                for yy in y..<(y + h - 1 - n % 2) { g[x, yy] = inks[n % inks.count] }
                if n % 3 == 0, x < 17 { for yy in y..<(y + h - 1 - n % 2) { g[x + 1, yy] = inks[n % inks.count] }; x += 1 }
                x += 1
                n += 1
            }
        }
        return g
    }

    private static func drawGallery() -> PixelGrid {
        var g = PixelGrid(width: 26, height: 18)
        func frame(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ back: Ink) {
            var p = Part()
            p.rect(x, y, x + w - 1, y + h - 1, .gold)
            p.rect(x + 1, y + 1, x + w - 2, y + h - 2, back)
            g.stamp(p, outline: .full)
        }
        frame(1, 6, 11, 11, .skyLight)
        for (x, y) in [(4, 13), (8, 13), (4, 12), (5, 12), (7, 12), (8, 12)] { g[x, y] = .fishOrange }     // 小猫头像
        for y in 8...11 { for x in 4...8 { g[x, y] = .fishOrange } }
        g[5, 10] = .outline; g[7, 10] = .outline; g[6, 9] = .pink
        frame(15, 9, 9, 8, .furCream)
        for (x, y) in [(18, 14), (20, 14), (17, 13), (18, 13), (19, 13), (20, 13), (21, 13), (18, 12), (19, 12), (20, 12), (19, 11)] { g[x, y] = .heart }
        frame(14, 1, 7, 6, .leaf)
        for x in 15...19 { g[x, 4] = .skyLight; g[x, 5] = .skyLight }
        g[17, 4] = .gold
        return g
    }

    private static func drawTree() -> PixelGrid {
        var g = PixelGrid(width: 21, height: 32)
        var pot = Part()
        pot.rect(7, 1, 13, 3, .heart)
        pot.rect(9, 4, 11, 5, .woodDark)
        g.stamp(pot, outline: .full)
        var tree = Part()
        for (y0, half) in [(6, 8), (12, 7), (18, 5)] {
            for k in 0...8 {
                let w = Int((Double(half) * (1 - Double(k) / 9)).rounded())
                for x in (10 - w)...(10 + w) { tree.add(x, y0 + k, (x + k) % 4 == 0 ? .leafDark : .leaf) }
            }
        }
        g.stamp(tree, outline: .full)
        for (x, y, ink) in [(5, 7, Ink.heart), (10, 8, .gold), (15, 7, .fishBlue), (7, 10, .gold), (13, 10, .heart), (6, 13, .fishBlue), (11, 14, .heart),
                            (14, 13, .gold), (9, 17, .gold), (8, 20, .heart), (12, 19, .fishBlue), (10, 23, .gold)] { g[x, y] = ink; g[x, y + 1] = ink }
        for (x, y) in [(10, 26), (10, 27), (10, 28), (10, 29), (8, 28), (9, 28), (11, 28), (12, 28), (9, 27), (11, 27), (9, 26), (11, 26)] { g[x, y] = .gold }
        g[10, 28] = .goldLight
        return g
    }

    private static func drawLights() -> PixelGrid {
        var g = PixelGrid(width: 24, height: 7)
        let inks: [Ink] = [.heart, .gold, .leaf, .fishBlue]
        for x in 0..<24 {
            let y = 6 - Int((sin(Double(x) / 24 * .pi) * 3).rounded())
            g[x, y] = .leafDark
            if x % 6 == 3 { g[x, y - 1] = inks[x / 6]; g[x, y - 2] = inks[x / 6] }
        }
        return g
    }
}
