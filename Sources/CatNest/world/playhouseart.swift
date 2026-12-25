import Foundation

/// 大一点的小家：狗垫、老虎窝、游乐屋。坐标单位是像素格，原点在画布左下角
extension PetHomeArt {

    // MARK: - 狗垫

    static func drawDogBed() -> PixelGrid {
        var g = PixelGrid(width: size(.dogBed).w, height: size(.dogBed).h)
        let c = center(.dogBed)
        // 靠背：后面高起来的一圈
        var back = Part()
        for y in (foot + 3)...(foot + 12) {
            let inset = y > foot + 9 ? (y - foot - 9) * 2 : 0
            for x in (c - 19 + inset)...(c + 18 - inset) { back.add(x, y, (x + y) % 5 == 0 ? .fishBlue : .fishLight) }
        }
        g.stamp(back, outline: .full)
        // 软垫
        var pad = Part()
        pad.roundRect(c - 15, foot + 2, c + 14, foot + 6, radius: 2) { x, y in y == foot + 6 ? .furCream : ((x + y) % 6 == 0 ? .clothDark : .cloth) }
        g.stamp(pad, outline: .full)
        // 前沿：矮矮的，中间一块小骨头
        var rim = Part()
        rim.roundRect(c - 20, foot, c + 19, foot + 3, radius: 1) { _, y in y == foot ? .fishBlue : .fishLight }
        g.stamp(rim, outline: .full)
        g[c - 3, foot + 1] = .white; g[c - 3, foot + 2] = .white
        g[c + 2, foot + 1] = .white; g[c + 2, foot + 2] = .white
        for x in (c - 2)...(c + 1) { g[x, foot + 1] = .white }
        return g
    }

    // MARK: - 老虎窝

    /// 洞口：一个大拱门
    static func inDen(_ x: Int, _ y: Int) -> Bool {
        let c = Double(center(.tigerDen)) - 0.5
        let dx = (Double(x) - c) / 24, dy = Double(y - foot) / 27
        return y > foot && dx * dx + dy * dy <= 1
    }

    static func drawTigerDen() -> PixelGrid {
        var g = PixelGrid(width: size(.tigerDen).w, height: size(.tigerDen).h)
        let c = center(.tigerDen)
        // 石头堆：一个大圆包，表面有一块一块的石头纹
        var rock = Part()
        for y in foot...(foot + 34) {
            for x in (c - 30)...(c + 29) {
                let dx = (Double(x) - Double(c) + 0.5) / 30.5, dy = Double(y - foot) / 34.5
                guard dx * dx * dx * dx + dy * dy <= 1, !inDen(x, y) else { continue }
                let seam = (x + (y / 6) * 5) % 11 == 0 || (y - foot) % 6 == 5
                rock.add(x, y, seam ? .mouseDark : ((x * 7 + y * 3) % 13 == 0 ? .cloudShade : .mouseGray))
            }
        }
        g.stamp(rock, outline: .full)
        // 洞里暗暗的，地上铺一层干草
        for y in (foot + 1)...(foot + 27) {
            for x in (c - 25)...(c + 24) where inDen(x, y) {
                var ink: Ink = .shelfDark
                if y <= foot + 4 { ink = (x * 3 + y) % 4 == 0 ? .goldDark : .sisal }
                g[x, y] = ink
            }
        }
        // 顶上长着草，洞口垂下来几根藤
        var moss = Part()
        for x in (c - 20)...(c + 19) {
            let dx = (Double(x) - Double(c) + 0.5) / 30.5
            let top = foot + Int((34.5 * (1 - dx * dx * dx * dx).squareRoot()).rounded(.down))
            for y in (top - 1 - (x * 5) % 3)...(top + (x % 4 == 0 ? 2 : 1)) { moss.add(x, y, (x + y) % 3 == 0 ? .leafDark : .leaf) }
        }
        g.stamp(moss, outline: .silhouette)
        for (i, dx) in [-17, -12, 11, 17].enumerated() {
            let top = foot + Int(27 * (1 - Double(dx * dx) / 576).squareRoot())
            for y in (top - 3 - i % 2 * 2)...top { g[c + dx, y] = y % 2 == 0 ? .leafDark : .leaf }
        }
        return g
    }

    // MARK: - 游乐屋

    /// 二楼地板（宠物踩在它上面一行）
    static let playFloor = foot + Int(PlayTour.floorY) - 1

    /// 剖开的两层小楼：左边是门和梯子，一楼海洋球池，二楼小阁楼，右边一条滑梯
    static func drawPlayhouse(level: Int) -> PixelGrid {
        var g = PixelGrid(width: size(.playhouse).w, height: size(.playhouse).h)
        let c = center(.playhouse)
        let l = c - 33, r = c + 12, wallTop = foot + 53

        // 后墙：浅色的墙纸，一楼二楼颜色不一样
        var wall = Part()
        for y in foot...wallTop {
            for x in l...r {
                let up = y > playFloor
                let dot = (x + (y / 5) * 3) % 8 == 0 && y % 5 == 2
                wall.add(x, y, up ? (dot ? .pink : .furCream) : (dot ? .cloud : .skyLight))
            }
        }
        g.stamp(wall, outline: .full)
        // 二楼的圆窗
        for y in (playFloor + 9)...(playFloor + 19) {
            for x in (c - 13)...(c - 3) {
                let dx = x - (c - 8), dy = y - (playFloor + 14), d = dx * dx + dy * dy
                if d <= 27 { g[x, y] = d > 17 ? .woodDark : (dx == 0 || dy == 0 ? .wood : .sky) }
            }
        }
        // 右墙：上下各留一个门洞
        for y in (playFloor + 24)...wallTop { g[r, y] = .woodDark; g[r - 1, y] = .wood }
        // 地板
        var floor = Part()
        floor.rect(l, playFloor - 2, r, playFloor, .wood)
        for x in stride(from: l, through: r, by: 7) { floor.rect(x, playFloor - 2, x, playFloor, .woodDark) }
        floor.rect(l, playFloor, r, playFloor, .woodLight)
        floor.rect(l, foot, r, foot, .woodDark)
        g.stamp(floor, outline: .full)
        // 梯子：从一楼穿过地板到二楼
        let lx = c + Int(PlayTour.ladderX)
        var ladder = Part()
        for y in (foot + 1)...(playFloor + 8) {
            ladder.add(lx - 4, y, .goldDark); ladder.add(lx + 3, y, .goldDark)
            if (y - foot) % 4 == 2 { for x in (lx - 3)...(lx + 2) { ladder.add(x, y, .gold) } }
        }
        g.stamp(ladder, outline: .silhouette)
        // 海洋球池
        let inks: [Ink] = [.heart, .gold, .fishBlue, .leaf, .fishOrange, .feather2]
        var pool = Part()
        for y in (foot + 1)...(foot + 5) {
            for x in (c - 17)...(c + 9) { pool.add(x, y, inks[((x + 40) / 2 * 5 + (y / 2) * 3) % inks.count]) }
        }
        pool.rect(c - 19, foot, c + 10, foot + 1, .fishBlue)
        g.stamp(pool, outline: .full)
        // 滑梯：和宠物滑下来的路线一样
        var chute = Part()
        for i in 0...120 {
            let p = PlayTour.slidePoint(Double(i) / 120)
            let x = c + Int(p.x.rounded()), y = foot + Int(p.y.rounded()) - 1
            chute.add(x, max(foot, y), .heartLight)
            chute.add(x, max(foot, y - 1), .heart)
            chute.add(x, max(foot, y - 2), .heart)
        }
        chute.rect(c + 34, foot, c + 38, foot + 1, .heart)
        g.stamp(chute, outline: .full)
        // 撑着滑梯的柱子
        for y in foot...(foot + 13) { g[c + 20, y] = .woodDark; g[c + 21, y] = .wood }
        // 屋顶：一条一条的帐篷顶
        var roof = Part()
        let mid = Double(l + r) / 2
        for y in (wallTop + 1)...(wallTop + 13) {
            let half = 26.0 * (1 - Double(y - wallTop - 1) / 13.5)
            for x in Int((mid - half).rounded())...Int((mid + half).rounded()) {
                let stripe = Int(((Double(x) - mid) / max(1, half) + 1) * 4.5) % 2 == 0
                roof.add(x, y, stripe ? .gold : .fishOrange)
            }
        }
        g.stamp(roof, outline: .full)
        var flag = Part()
        let fx = Int(mid)
        flag.rect(fx, wallTop + 14, fx, wallTop + 18, .woodDark)
        flag.rect(fx + 1, wallTop + 16, fx + 5, wallTop + 18, .heart)
        g.stamp(flag, outline: .full)

        if level >= 2 {     // 2 级：二楼挂一个铃铛球，墙边一排抓板
            for y in (playFloor + 16)...(playFloor + 23) { g[c + 4, y] = .sisalDark }
            var bell = Part()
            bell.ellipse(cx: Double(c + 4), cy: Double(playFloor + 14), rx: 2, ry: 2) { x, _ in x < c + 4 ? .goldLight : .gold }
            g.stamp(bell, outline: .full)
        }
        if level >= 3 {     // 3 级：屋檐下一串彩旗
            for (i, x) in stride(from: l + 2, through: r - 3, by: 5).enumerated() {
                let ink = inks[i % inks.count]
                for k in 0..<3 { for d in k..<(5 - k) where d < 5 { g[x + d - 1, wallTop - 1 - k] = ink } }
            }
        }
        return g
    }
}
