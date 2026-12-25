import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// 木牌上要显示的东西（学习模式每次画之前给一份）
struct StudyFace: Equatable {
    var phase: StudyTimer.Phase = .ready
    var seconds: Int = Int(StudyTimer.studySeconds)   // 还剩几秒
    var progress: Double = 0                            // 这一段走了多少（0 到 1）
    var paused = false
    var rounds = 0                                      // 今天学完了几轮
    var blink = false                                   // 等你摇的时候，小三角一闪一闪
}

/// 学习模式木牌时钟的像素画。
///
/// 画布 80 x 46 格：最上面中间钉着一颗钉子（转动的中心），两根绳子挂着一块木牌，
/// 木牌上贴着一张白纸条写着倒计时，左上角是小图标（书 = 学习、茶杯 = 休息），右上角是番茄（学完几轮）。
/// 摇晃的时候整张画绕钉子转一个角度（rotated）。
enum StudyClockArt {
    static let w = 80
    static let h = 46
    /// 钉子的位置（转动中心，格子中心算）
    static let pivot = CGPoint(x: 40, y: 44.5)
    /// 最多摆多少（弧度，大概 45 度）
    static let maxAngle: CGFloat = 0.65

    // 木牌的范围
    static let plankX0 = 23, plankX1 = 56
    static let plankY0 = 8, plankY1 = 33
    // 白纸条的范围
    static let cardX0 = 26, cardX1 = 53
    static let cardY0 = 13, cardY1 = 24

    // MARK: - 数字（每个 4 x 7 格，第一行是最上面）

    static let digits: [[String]] = [
        [".##.", "#..#", "#..#", "#..#", "#..#", "#..#", ".##."],     // 0
        [".#..", "##..", ".#..", ".#..", ".#..", ".#..", "###."],     // 1
        [".##.", "#..#", "...#", "..#.", ".#..", "#...", "####"],     // 2
        ["###.", "...#", "...#", ".##.", "...#", "...#", "###."],     // 3
        ["#..#", "#..#", "#..#", "####", "...#", "...#", "...#"],     // 4
        ["####", "#...", "###.", "...#", "...#", "#..#", ".##."],     // 5
        [".##.", "#...", "#...", "###.", "#..#", "#..#", ".##."],     // 6
        ["####", "...#", "..#.", "..#.", ".#..", ".#..", ".#.."],     // 7
        [".##.", "#..#", "#..#", ".##.", "#..#", "#..#", ".##."],     // 8
        [".##.", "#..#", "#..#", ".###", "...#", "...#", ".##."],     // 9
    ]

    /// "12:34" 这样的文字
    static func clockText(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let m = min(99, s / 60)
        let mm = m < 10 ? "0\(m)" : "\(m)"
        let ss = s % 60 < 10 ? "0\(s % 60)" : "\(s % 60)"
        return mm + ":" + ss
    }

    /// 文字有多宽（数字 4 格，冒号 1 格，中间空 1 格）
    static func textWidth(_ text: String) -> Int {
        var w = 0
        for (i, ch) in text.enumerated() {
            if i > 0 { w += 1 }
            w += ch == ":" ? 1 : 4
        }
        return w
    }

    /// 把文字写到 part 上，左下角在 (x, y)
    static func writeText(_ text: String, x: Int, y: Int, ink: Ink, into part: inout Part) {
        var cx = x
        for ch in text {
            if ch == ":" {
                part.add(cx, y + 2, ink)
                part.add(cx, y + 4, ink)
                cx += 2
                continue
            }
            guard let n = ch.wholeNumberValue, n >= 0, n < 10 else { continue }
            let rows = digits[n]
            for (r, row) in rows.enumerated() {
                for (c, mark) in row.enumerated() where mark == "#" {
                    part.add(cx + c, y + 6 - r, ink)
                }
            }
            cx += 5
        }
    }

    // MARK: - 整张画（没转的样子）

    /// 只有木牌本身（没有绳子和钉子），挂在正下方的位置
    static func plank(_ face: StudyFace) -> PixelGrid {
        var g = PixelGrid(width: w, height: h)

        // 木牌：上面一行亮一点，横着几道深色木纹
        var plank = Part()
        plank.roundRect(plankX0, plankY0, plankX1, plankY1, radius: 2) { x, y in
            if y == plankY1 { return .woodLight }
            if y == plankY0 { return .woodDark }
            if (y == 29 && (x % 9) < 5) || (y == 11 && (x % 7) > 3) { return .woodDark }
            return .wood
        }
        g.stamp(plank)

        // 铁环和钉子
        var metal = Part()
        metal.rect(26, 33, 27, 34, .gold)
        metal.rect(52, 33, 53, 34, .gold)
        g.stamp(metal, outline: .none)

        // 白纸条（下面一行有点影子）
        var card = Part()
        card.rect(cardX0, cardY0, cardX1, cardY1, .white)
        card.rect(cardX0, cardY0, cardX1, cardY0, .whiteShade)
        g.stamp(card)

        // 倒计时数字
        let text = clockText(face.seconds)
        let tw = textWidth(text)
        var ink = Part()
        let tx = cardX0 + (cardX1 - cardX0 + 1 - tw) / 2
        writeText(text, x: tx, y: 15, ink: .outline, into: &ink)
        g.stamp(ink, outline: .none)

        // 进度条：学习是金色，休息是绿色
        var bar = Part()
        let bx0 = 27, bx1 = 52
        bar.rect(bx0, 10, bx1, 11, .woodDark)
        let filled = Int((Double(bx1 - bx0 + 1) * min(1, max(0, face.progress))).rounded())
        if filled > 0 {
            bar.rect(bx0, 10, bx0 + filled - 1, 11, face.phase == .rest ? .leaf : .gold)
        }
        g.stamp(bar, outline: .none)

        drawIcon(face, into: &g)
        drawRounds(face.rounds, into: &g)
        return g
    }

    /// 左上角的小图标
    private static func drawIcon(_ face: StudyFace, into g: inout PixelGrid) {
        var icon = Part()
        if face.paused {
            // 暂停：两根竖条
            icon.rect(27, 26, 28, 31, .outline)
            icon.rect(30, 26, 31, 31, .outline)
            g.stamp(icon, outline: .none)
            return
        }
        switch face.phase {
        case .ready:
            // 一闪一闪的小三角：摇一摇就开始
            guard !face.blink else { return }
            icon.rect(27, 26, 27, 31, .leaf)
            icon.rect(28, 27, 28, 30, .leaf)
            icon.rect(29, 28, 29, 29, .leaf)
            g.stamp(icon, outline: .silhouette)
        case .study:
            // 一本打开的书
            icon.rect(26, 27, 28, 30, .white)
            icon.rect(30, 27, 32, 30, .white)
            icon.rect(29, 26, 29, 30, .heart)
            icon.add(27, 29, .whiteShade); icon.add(31, 29, .whiteShade)
            icon.add(27, 28, .whiteShade); icon.add(31, 28, .whiteShade)
            g.stamp(icon)
        case .rest:
            // 冒热气的茶杯
            icon.rect(26, 26, 30, 29, .white)
            icon.rect(27, 26, 29, 26, .whiteShade)
            icon.add(31, 28, .white)
            icon.add(31, 27, .white)
            g.stamp(icon)
            var steam = Part()
            steam.add(27, 31, .whiteShade)
            steam.add(29, 32, .whiteShade)
            g.stamp(steam, outline: .none)
        }
    }

    /// 右上角四个小番茄：学完几轮就亮几个（满 4 个以后重新数）
    private static func drawRounds(_ rounds: Int, into g: inout PixelGrid) {
        let lit = rounds <= 0 ? 0 : ((rounds - 1) % 4) + 1
        var tomatoes = Part()
        for i in 0..<4 {
            let x = 51 - i * 4
            if i < lit {
                tomatoes.rect(x, 27, x + 1, 28, .heart)
                tomatoes.add(x, 29, .leaf)
            } else {
                tomatoes.rect(x, 27, x + 1, 28, .woodDark)
            }
        }
        g.stamp(tomatoes, outline: .none)
    }

    // MARK: - 摆动

    /// 钉子到木牌顶边中间的距离（格）：摆的时候木牌沿着这个半径的圆弧走
    static let swingRadius: CGFloat = 24

    /// 摆到 angle（弧度）时，木牌往右 / 往上挪了几格
    static func swingOffset(_ angle: CGFloat) -> (dx: Int, dy: Int) {
        let dx = swingRadius * sin(angle)
        let dy = swingRadius * (1 - cos(angle))
        return (Int(dx.rounded()), Int(dy.rounded()))
    }

    /// 整张画：钉子 + 两根绳子 + 木牌。
    /// 摆的时候木牌不歪，一直竖着（像素也一直是方方正正的），只是沿着圆弧左右荡，绳子跟着重新拉直。
    static func draw(_ face: StudyFace, angle: CGFloat = 0) -> PixelGrid {
        let board = plank(face)
        let (dx, dy) = swingOffset(angle)
        var g = PixelGrid(width: w, height: h)

        var rope = Part()
        rope.line(40, 44, 27 + dx, 34 + dy, .sisal)
        rope.line(39, 44, 52 + dx, 34 + dy, .sisal)
        g.stamp(rope, outline: .none)

        for y in 0..<h {
            for x in 0..<w {
                let ink = board[x - dx, y - dy]
                if ink != .clear { g[x, y] = ink }
            }
        }

        var nail = Part()
        nail.rect(39, 44, 40, 45, .knob)
        g.stamp(nail, outline: .none)
        return g
    }
}
