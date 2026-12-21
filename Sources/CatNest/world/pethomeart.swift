#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// 送的小家：猫的小房子、蛇的玻璃饲养箱。不用买，家里有这种宠物就有
enum PetHomeKind: String, Codable, CaseIterable {
    case catHouse
    case terrarium
}

/// 小家的存档：你把它拖到了哪里（nil = 默认位置）
struct PetHomeState: Codable, Equatable {
    var offsetX: Double? = nil
}

/// 小家的规则：纯计算，方便写测试
enum PetHomeRules {
    /// 家里有没有这种宠物（有才摆出来）
    static func wanted(_ kind: PetHomeKind, cats: Int, snakes: Int) -> Bool {
        switch kind {
        case .catHouse: return cats > 0
        case .terrarium: return snakes > 0
        }
    }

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

    /// 从中心线往左右各占几格（不含描边）
    static func half(_ kind: PetHomeKind) -> Int {
        switch kind {
        case .catHouse: return 19       // 屋檐
        case .terrarium: return 20
        }
    }

    /// 画出来的最高一行
    static func topRow(_ kind: PetHomeKind) -> Int {
        switch kind {
        case .catHouse: return foot + 35
        case .terrarium: return foot + 27
        }
    }

    static func draw(_ kind: PetHomeKind) -> PixelGrid {
        switch kind {
        case .catHouse: return drawCatHouse()
        case .terrarium: return drawTerrarium()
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
}
