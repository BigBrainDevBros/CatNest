#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// 像素的"颜料编号"。真正的颜色由 Palette 决定。
/// `UInt8` 原始值让每个像素只占 1 个字节。
enum Ink: UInt8, CaseIterable {
    case clear = 0
    case outline, base, stripe, shade, white, whiteShade
    case eye, lid, nose, innerEar, blush, tongue
    case bowl, bowlDark, bowlRim, food, foodLight
    case heart, heartLight, zzz
    // 玩具和家具用的颜料
    case yarn, yarnDark, yarnLight
    case gold, goldDark, goldLight
    case mouseGray, mouseDark, pink
    case wood, woodDark, woodLight, knob
    case feather1, feather2, feather3
    case laserBody, laserRed, laserGlow
    case cardboard, cardboardDark, cardboardLight
    case sisal, sisalDark
    case fishBlue, fishOrange, fishLight
    case leaf, leafDark, cloth, clothDark
    case plastic, plasticDark, bubble, bubbleShine
    case shelf, shelfDark, slot, sparkle, note
    // 小狗和遛狗的草地用的颜料
    case fur, furShade, furCream, dogNose, collar, collarTag
    case sky, skyLight, cloud, cloudShade, hill, hillDark, grass, grassDark, grassLight
    case dirt, dirtDark, flowerY, flowerW, flowerP, trunk, trunkDark, ball, ballLine
    // 猫咪饰品颜料
    case accessoryPrimary, accessoryAccent
}

/// 一个像素：位置 + 颜料
struct Pixel {
    let x: Int
    let y: Int
    let ink: Ink
}

/// 一个"部件"（身体、头、腿、尾巴……）其实就是一堆像素。
struct Part {
    private(set) var pixels: [Pixel] = []

    mutating func add(_ x: Int, _ y: Int, _ ink: Ink) {
        pixels.append(Pixel(x: x, y: y, ink: ink))
    }

    /// 画一个圆角矩形。`ink` 闭包决定每个格子用什么颜料（这样可以画条纹、白斑）。
    mutating func roundRect(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int,
                            radius: Int, ink: (Int, Int) -> Ink) {
        guard x1 >= x0, y1 >= y0 else { return }
        for y in y0...y1 {
            for x in x0...x1 {
                let dx = min(x - x0, x1 - x)
                let dy = min(y - y0, y1 - y)
                if dx + dy < radius { continue }      // 切掉四个角
                add(x, y, ink(x, y))
            }
        }
    }

    /// 实心矩形，一种颜色
    mutating func rect(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ ink: Ink) {
        roundRect(x0, y0, x1, y1, radius: 0) { _, _ in ink }
    }

    /// 实心椭圆（rx == ry 就是圆）。用每个格子的中心点判断在不在椭圆里。
    mutating func ellipse(cx: Double, cy: Double, rx: Double, ry: Double, ink: (Int, Int) -> Ink) {
        let x0 = Int((cx - rx).rounded(.down)), x1 = Int((cx + rx).rounded(.up))
        let y0 = Int((cy - ry).rounded(.down)), y1 = Int((cy + ry).rounded(.up))
        for y in y0...y1 {
            for x in x0...x1 {
                let dx = (Double(x) - cx) / rx, dy = (Double(y) - cy) / ry
                if dx * dx + dy * dy <= 1.08 { add(x, y, ink(x, y)) }
            }
        }
    }

    /// 一条直线（Bresenham 算法：只用整数加减就能画出斜线）
    mutating func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ ink: Ink) {
        var x = x0, y = y0
        let dx = abs(x1 - x0), dy = -abs(y1 - y0)
        let sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1
        var err = dx + dy
        while true {
            add(x, y, ink)
            if x == x1 && y == y1 { break }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x += sx }
            if e2 <= dx { err += dx; y += sy }
        }
    }
}

/// 描边方式
enum OutlineMode {
    case full        // 描边会盖住之前画的东西（用来画出头和身体之间的分界线）
    case silhouette  // 只在空白处描边（腿和身体会自然连在一起）
    case none
}

/// 一个方框（单位：像素格），用来记录猫实际占了哪些格子
struct GridBox: Equatable {
    var minX: Int
    var minY: Int
    var maxX: Int
    var maxY: Int

    var width: Int { maxX - minX + 1 }
    var height: Int { maxY - minY + 1 }

    func contains(_ x: Int, _ y: Int, margin: Int = 0) -> Bool {
        x >= minX - margin && x <= maxX + margin && y >= minY - margin && y <= maxY + margin
    }
}

/// 一块像素画布。坐标原点在左下角，y 向上（和 macOS 屏幕坐标一致）。
struct PixelGrid {
    let width: Int
    let height: Int
    private var cells: [Ink]
    /// 锚点：画的时候顺手记下的一个特殊位置（比如猫嘴、逗猫棒的羽毛尖），翻转时会跟着翻
    var anchor: (x: Int, y: Int)?

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        cells = [Ink](repeating: .clear, count: width * height)
    }

    func contains(_ x: Int, _ y: Int) -> Bool {
        x >= 0 && y >= 0 && x < width && y < height
    }

    /// 下标语法：grid[x, y] 读写一个像素。超出画布的读写会被忽略。
    subscript(x: Int, y: Int) -> Ink {
        get { contains(x, y) ? cells[y * width + x] : .clear }
        set { if contains(x, y) { cells[y * width + x] = newValue } }
    }

    /// 把一个部件"盖"到画布上：先在它周围描一圈深色边，再填颜色。
    /// 自动描边是像素画的常用技巧——我们只管画色块，轮廓线自动生成。
    mutating func stamp(_ part: Part, outline: OutlineMode = .full) {
        if outline != .none {
            var occupied = Set<Int>()
            for p in part.pixels { occupied.insert(Self.key(p.x, p.y)) }
            for p in part.pixels {
                for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                    let nx = p.x + dx, ny = p.y + dy
                    if occupied.contains(Self.key(nx, ny)) { continue }
                    if outline == .silhouette && self[nx, ny] != .clear { continue }
                    self[nx, ny] = .outline
                }
            }
        }
        for p in part.pixels { self[p.x, p.y] = p.ink }
    }

    private static func key(_ x: Int, _ y: Int) -> Int { (y + 64) * 4096 + (x + 64) }

    /// 左右镜像（猫转身）
    mutating func flipHorizontally() {
        for y in 0..<height {
            for x in 0..<(width / 2) {
                let a = y * width + x, b = y * width + (width - 1 - x)
                cells.swapAt(a, b)
            }
        }
        if let a = anchor { anchor = (width - 1 - a.x, a.y) }
    }

    /// 所有非透明像素的外框
    var boundingBox: GridBox? {
        var box: GridBox?
        for y in 0..<height {
            for x in 0..<width where cells[y * width + x] != .clear {
                if var b = box {
                    b.minX = min(b.minX, x); b.maxX = max(b.maxX, x)
                    b.minY = min(b.minY, y); b.maxY = max(b.maxY, y)
                    box = b
                } else {
                    box = GridBox(minX: x, minY: y, maxX: x, maxY: y)
                }
            }
        }
        return box
    }

    /// 生成一张 1 格 = 1 像素的小图。显示时再用"最近邻"放大，保持像素颗粒感。
    func makeImage(palette: Palette) -> CGImage {
        #if !canImport(CoreGraphics)
        // Windows：直接拼出 0xAARRGGBB 的像素（第 0 行在最上面）
        var px = [UInt32](repeating: 0, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                let ink = cells[y * width + x]
                if ink == .clear { continue }
                let (r, g, b) = palette.color(ink).bytes
                px[(height - 1 - y) * width + x] = 0xFF00_0000 | UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b)
            }
        }
        return CGImage(width: width, height: height, pixels: px)
        #else
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let ink = cells[y * width + x]
                if ink == .clear { continue }
                let (r, g, b) = palette.color(ink).bytes
                let row = height - 1 - y          // 图片的第 0 行在最上面，我们的 y=0 在最下面
                let i = (row * width + x) * 4
                bytes[i] = r; bytes[i + 1] = g; bytes[i + 2] = b; bytes[i + 3] = 255
            }
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        return CGImage(width: width, height: height,
                       bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false,
                       intent: .defaultIntent)!
        #endif
    }

    /// 只要有内容的那一块（比如把玩具缩小放进柜子格子里）
    func makeCroppedImage(palette: Palette) -> (image: CGImage, box: GridBox)? {
        guard let box = boundingBox else { return nil }
        let rect = CGRect(x: box.minX, y: height - 1 - box.maxY, width: box.width, height: box.height)
        guard let image = makeImage(palette: palette).cropping(to: rect) else { return nil }
        return (image, box)
    }

    /// 用字符串画小图标（爱心、Z），`#` 是主色，`o` 是高光，`.` 是透明。第一行是最上面一行。
    static func fromRows(_ rows: [String], main: Ink, highlight: Ink, outline: Bool = true) -> PixelGrid {
        let w = (rows.map(\.count).max() ?? 0) + 2
        let h = rows.count + 2
        var part = Part()
        for (i, row) in rows.enumerated() {
            let y = h - 2 - i
            for (j, ch) in row.enumerated() {
                switch ch {
                case "#": part.add(j + 1, y, main)
                case "o": part.add(j + 1, y, highlight)
                default: break
                }
            }
        }
        var g = PixelGrid(width: w, height: h)
        g.stamp(part, outline: outline ? .full : .none)
        return g
    }
}
