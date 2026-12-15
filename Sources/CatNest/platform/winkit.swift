#if !canImport(AppKit) || WINSHIM
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// =============================================================================
// WinKit：Windows 上的"仿 AppKit"。
//
// 共用代码（猫、玩具、面板……）是照着 Mac 的 AppKit 写的：NSColor、NSFont、NSView、NSWindow……
// Windows 上没有这些。与其把共用代码改成两套，不如在 Windows 上自己写一份"长得一样"的小 AppKit，
// 只实现 CatNest 真正用到的那一点点功能，底下再交给 Backend（WinBackend.swift，真正调用 Win32）。
//
// 这个文件：基础类型 + 画布（颜色、字体、文字、图片、填矩形）。
// 窗口、视图、屏幕、鼠标事件在 WinWindows.swift。
//
// 在 Mac 上加 -D WINSHIM 也会编译这些文件（只做类型检查），所以这里不能直接调用 Win32。
// =============================================================================

// MARK: - Windows 上缺的 CoreGraphics / QuartzCore 小零件

#if !canImport(CoreGraphics)
/// 二维向量（速度用）
struct CGVector: Equatable {
    var dx: CGFloat
    var dy: CGFloat
    init(dx: CGFloat, dy: CGFloat) {
        self.dx = dx
        self.dy = dy
    }
    static let zero = CGVector(dx: 0, dy: 0)
}

/// 一张小图：每个像素一个 UInt32，格式是 0xAARRGGBB（已经预乘过透明度），第 0 行在最上面。
/// 这正好是 Windows 位图（BGRA，小端）在内存里的样子，贴到窗口上不用再转换。
final class CGImage {
    let width: Int
    let height: Int
    let pixels: [UInt32]

    init(width: Int, height: Int, pixels: [UInt32]) {
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// 裁出一块（rect 的原点在左上角，跟 Mac 的 CGImage.cropping 一样）
    func cropping(to rect: CGRect) -> CGImage? {
        let x0 = max(0, Int(rect.minX)), y0 = max(0, Int(rect.minY))
        let x1 = min(width, Int(rect.maxX)), y1 = min(height, Int(rect.maxY))
        guard x1 > x0, y1 > y0 else { return nil }
        var out = [UInt32](repeating: 0, count: (x1 - x0) * (y1 - y0))
        for y in y0..<y1 {
            for x in x0..<x1 { out[(y - y0) * (x1 - x0) + (x - x0)] = pixels[y * width + x] }
        }
        return CGImage(width: x1 - x0, height: y1 - y0, pixels: out)
    }

    var winPixels: [UInt32] { pixels }
}
#else
extension CGImage {
    /// Mac 上做类型检查时用不到真正的像素
    var winPixels: [UInt32] { [] }
}
#endif

#if os(Windows)
typealias pid_t = Int32
#endif

#if !canImport(QuartzCore)
typealias CFTimeInterval = Double
/// 一个只会往前走的时钟（秒），用来算动画
func CACurrentMediaTime() -> CFTimeInterval { ProcessInfo.processInfo.systemUptime }
#endif

/// 窗口编号（Windows 上存的是 HWND 的数值，HWND 保证只用低 32 位）
typealias CGWindowID = UInt32

// MARK: - 颜色

final class NSColor {
    let r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat

    init(srgbRed r: CGFloat, green g: CGFloat, blue b: CGFloat, alpha a: CGFloat) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    convenience init(red r: CGFloat, green g: CGFloat, blue b: CGFloat, alpha a: CGFloat) {
        self.init(srgbRed: r, green: g, blue: b, alpha: a)
    }

    convenience init(white w: CGFloat, alpha a: CGFloat) {
        self.init(srgbRed: w, green: w, blue: w, alpha: a)
    }

    static let white = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    static let black = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
    static let clear = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0)

    func withAlphaComponent(_ alpha: CGFloat) -> NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
    }

    /// 之后的 NSRect.fill() 用这个颜色
    func setFill() { NSGraphicsContext.current?.fillColor = self }
    func set() { setFill() }

    /// 预乘过透明度的 0xAARRGGBB
    var premultiplied: UInt32 {
        let al = max(0, min(1, a))
        func c(_ v: CGFloat) -> UInt32 { UInt32((max(0, min(1, v)) * al * 255).rounded()) }
        return UInt32((al * 255).rounded()) << 24 | c(r) << 16 | c(g) << 8 | c(b)
    }

    /// Windows 的 COLORREF 是 0x00BBGGRR
    var colorRef: UInt32 {
        func c(_ v: CGFloat) -> UInt32 { UInt32((max(0, min(1, v)) * 255).rounded()) }
        return c(b) << 16 | c(g) << 8 | c(r)
    }
}

// MARK: - 字体

/// 字体：Windows 上统一用"微软雅黑 UI"，中英文都好看
final class NSFont {
    struct Weight: Equatable {
        let value: Int          // GDI 的粗细：400 常规，700 粗体
        static let regular = Weight(value: 400)
        static let medium = Weight(value: 500)
        static let semibold = Weight(value: 600)
        static let bold = Weight(value: 700)
        static let heavy = Weight(value: 800)
        static let black = Weight(value: 900)
    }

    /// 字体的"设计"（圆体、等宽……）。Windows 上没有系统圆体，就用普通字体
    struct Descriptor {
        enum Design { case `default`, rounded, monospaced, serif }
        let font: NSFont
        func withDesign(_ design: Design) -> Descriptor? { self }
    }

    let pointSize: CGFloat
    let weight: Weight

    init(size: CGFloat, weight: Weight) {
        pointSize = size
        self.weight = weight
    }

    convenience init?(descriptor: Descriptor, size: CGFloat) {
        self.init(size: size, weight: descriptor.font.weight)
    }

    var fontDescriptor: Descriptor { Descriptor(font: self) }

    static func systemFont(ofSize size: CGFloat, weight: Weight = .regular) -> NSFont {
        NSFont(size: size, weight: weight)
    }

    static func boldSystemFont(ofSize size: CGFloat) -> NSFont { NSFont(size: size, weight: .bold) }

    static var systemFontSize: CGFloat { 13 }
}

typealias NSFontDescriptor = NSFont.Descriptor

// MARK: - 文字排版

enum NSLineBreakMode { case byWordWrapping, byCharWrapping, byClipping, byTruncatingHead, byTruncatingTail, byTruncatingMiddle }
enum NSTextAlignment { case left, right, center, justified, natural }

class NSParagraphStyle {
    var lineBreakMode: NSLineBreakMode = .byWordWrapping
    var alignment: NSTextAlignment = .natural
    var lineSpacing: CGFloat = 0
    var minimumLineHeight: CGFloat = 0
    var maximumLineHeight: CGFloat = 0
}

final class NSMutableParagraphStyle: NSParagraphStyle {}

extension NSAttributedString.Key {
    static let font = NSAttributedString.Key("NSFont")
    static let foregroundColor = NSAttributedString.Key("NSColor")
    static let paragraphStyle = NSAttributedString.Key("NSParagraphStyle")
}

extension NSString {
    struct DrawingOptions: OptionSet {
        let rawValue: Int
        static let usesLineFragmentOrigin = DrawingOptions(rawValue: 1)
        static let truncatesLastVisibleLine = DrawingOptions(rawValue: 2)
        static let usesFontLeading = DrawingOptions(rawValue: 4)
    }
}

/// 一段文字要怎么画（交给 Backend 用 GDI 画）
struct TextStyle {
    var size: CGFloat           // 点
    var weight: Int             // GDI 粗细
    var color: NSColor
    var wrap: Bool              // 自动换行
    var ellipsis: Bool          // 放不下就用"…"结尾
    var alignment: NSTextAlignment
}

extension NSAttributedString {
    /// 我们的面板每段文字只用一种字体和颜色，所以只看第一个字的属性
    var winStyle: TextStyle {
        let attrs = length > 0 ? attributes(at: 0, effectiveRange: nil) : [:]
        let font = attrs[.font] as? NSFont ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let color = attrs[.foregroundColor] as? NSColor ?? .black
        let para = attrs[.paragraphStyle] as? NSParagraphStyle
        let truncTail = para?.lineBreakMode == .byTruncatingTail
        return TextStyle(size: font.pointSize, weight: font.weight.value, color: color,
                         wrap: !truncTail, ellipsis: truncTail, alignment: para?.alignment ?? .natural)
    }

    /// 一行排下来要多大（点）
    func size() -> NSSize {
        var st = winStyle
        st.wrap = false
        return Backend.measureText(string, style: st, maxWidth: nil)
    }

    /// 在 maxWidth 宽里自动换行后要多大
    func boundingRect(with size: NSSize, options: NSString.DrawingOptions = [], context: Any? = nil) -> NSRect {
        let s = Backend.measureText(string, style: winStyle, maxWidth: size.width)
        return NSRect(x: 0, y: 0, width: s.width, height: min(s.height, size.height))
    }

    /// 从 p 开始画一行（翻转的视图里 p 是左上角）
    func draw(at p: NSPoint) {
        guard let ctx = NSGraphicsContext.current else { return }
        var st = winStyle
        st.wrap = false
        let s = Backend.measureText(string, style: st, maxWidth: nil)
        ctx.drawText(string, style: st, in: NSRect(x: p.x, y: p.y, width: s.width + 2, height: s.height))
    }

    /// 在 rect 里画（会自动换行，放不下最后一行用"…"）
    func draw(with rect: NSRect, options: NSString.DrawingOptions = [], context: Any? = nil) {
        guard let ctx = NSGraphicsContext.current else { return }
        var st = winStyle
        if options.contains(.truncatesLastVisibleLine) { st.ellipsis = true }
        ctx.drawText(string, style: st, in: rect)
    }
}

// MARK: - 图片

enum NSImageInterpolation: UInt { case `default` = 0, none = 1, low = 2, medium = 4, high = 3 }
enum NSCompositingOperation { case sourceOver, copy }

final class NSImage {
    let cgImage: CGImage
    let size: NSSize

    init(cgImage: CGImage, size: NSSize) {
        self.cgImage = cgImage
        self.size = size
    }

    struct HintKey: Hashable {
        let rawValue: String
        static let interpolation = HintKey(rawValue: "interpolation")
    }

    /// 把整张图画到 rect 里（总是"最近邻"放大，保持像素颗粒感）
    func draw(in rect: NSRect, from: NSRect = .zero, operation: NSCompositingOperation = .sourceOver,
              fraction: CGFloat = 1, respectFlipped: Bool = true, hints: [HintKey: Any]? = nil) {
        NSGraphicsContext.current?.drawImage(cgImage, in: rect, alpha: fraction)
    }
}

typealias NSImageRep = NSImage

// MARK: - 画布

/// 一块像素画布。每个像素 0xAARRGGBB（预乘透明度），第 0 行在最上面。
struct WinCanvas {
    let width: Int
    let height: Int
    var pixels: [UInt32]

    init(width: Int, height: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
        pixels = [UInt32](repeating: 0, count: self.width * self.height)
    }

    /// 填一个像素矩形（会和下面的颜色混合）
    mutating func fill(x0: Int, y0: Int, x1: Int, y1: Int, color c: UInt32) {
        let xa = max(0, x0), xb = min(width, x1), ya = max(0, y0), yb = min(height, y1)
        guard xb > xa, yb > ya else { return }
        let a = c >> 24
        if a == 0 { return }
        for y in ya..<yb {
            let row = y * width
            if a == 255 {
                for x in xa..<xb { pixels[row + x] = c }
            } else {
                for x in xa..<xb { pixels[row + x] = Self.over(c, pixels[row + x]) }
            }
        }
    }

    /// 把一张图用最近邻缩放画到像素矩形 (dx, dy, dw, dh) 里，alpha = 整体透明度
    mutating func blit(_ img: CGImage, dx: Int, dy: Int, dw: Int, dh: Int, alpha: CGFloat) {
        let src = img.winPixels
        guard dw > 0, dh > 0, src.count == img.width * img.height, !src.isEmpty else { return }
        let fade = UInt32(max(0, min(1, alpha)) * 255)
        let xa = max(0, dx), xb = min(width, dx + dw), ya = max(0, dy), yb = min(height, dy + dh)
        guard xb > xa, yb > ya else { return }
        for y in ya..<yb {
            let sy = min(img.height - 1, (y - dy) * img.height / dh)
            let srow = sy * img.width, drow = y * width
            for x in xa..<xb {
                let sx = min(img.width - 1, (x - dx) * img.width / dw)
                var s = src[srow + sx]
                if s >> 24 == 0 { continue }
                if fade < 255 { s = Self.scale(s, fade) }
                pixels[drow + x] = s >> 24 == 255 ? s : Self.over(s, pixels[drow + x])
            }
        }
    }

    /// 预乘颜色的"盖在上面"：out = src + dst × (1 − srcAlpha)
    static func over(_ s: UInt32, _ d: UInt32) -> UInt32 {
        let inv = 255 - (s >> 24)
        func ch(_ shift: UInt32) -> UInt32 {
            let v = ((s >> shift) & 0xFF) + ((d >> shift) & 0xFF) * inv / 255
            return min(255, v) << shift
        }
        return ch(24) | ch(16) | ch(8) | ch(0)
    }

    /// 整个颜色（包括透明度）乘以 k/255
    static func scale(_ s: UInt32, _ k: UInt32) -> UInt32 {
        func ch(_ shift: UInt32) -> UInt32 { (((s >> shift) & 0xFF) * k / 255) << shift }
        return ch(24) | ch(16) | ch(8) | ch(0)
    }
}

/// "现在往哪块画布上画"。视图的 draw(_:) 里用的 NSRect.fill()、文字、图片都画到这里。
final class NSGraphicsContext {
    /// 正在画的那个视图的画布（同一时间只画一个视图）
    nonisolated(unsafe) static var current: NSGraphicsContext?

    var canvas: WinCanvas
    let scale: CGFloat          // 1 点 = 几个像素
    let flipped: Bool           // 视图是不是"原点在左上角"
    let viewHeight: CGFloat     // 视图高度（点）
    var fillColor: NSColor = .black
    var imageInterpolation: NSImageInterpolation = .default

    init(canvas: WinCanvas, scale: CGFloat, flipped: Bool, viewHeight: CGFloat) {
        self.canvas = canvas
        self.scale = scale
        self.flipped = flipped
        self.viewHeight = viewHeight
    }

    /// 视图坐标里的矩形 → 画布上的像素矩形（左上角、宽、高）
    func pixelRect(_ r: NSRect) -> (x: Int, y: Int, w: Int, h: Int) {
        let top = flipped ? r.minY : viewHeight - r.maxY
        let x0 = Int((r.minX * scale).rounded()), y0 = Int((top * scale).rounded())
        let x1 = Int((r.maxX * scale).rounded()), y1 = Int(((top + r.height) * scale).rounded())
        return (x0, y0, x1 - x0, y1 - y0)
    }

    func fill(_ r: NSRect, color: NSColor) {
        let p = pixelRect(r)
        canvas.fill(x0: p.x, y0: p.y, x1: p.x + p.w, y1: p.y + p.h, color: color.premultiplied)
    }

    func drawImage(_ img: CGImage, in r: NSRect, alpha: CGFloat) {
        let p = pixelRect(r)
        canvas.blit(img, dx: p.x, dy: p.y, dw: p.w, dh: p.h, alpha: alpha)
    }

    func drawText(_ s: String, style: TextStyle, in r: NSRect) {
        let p = pixelRect(r)
        Backend.drawText(s, style: style, scale: scale, into: &canvas, x: p.x, y: p.y, w: p.w, h: p.h)
    }
}

extension NSRect {
    /// 用当前颜色（NSColor.setFill() 设的）填满这个矩形
    func fill() {
        guard let ctx = NSGraphicsContext.current else { return }
        ctx.fill(self, color: ctx.fillColor)
    }
}

/// 动画：Windows 版不做淡入淡出，直接到最终状态
final class NSAnimationContext {
    var duration: TimeInterval = 0
    static func runAnimationGroup(_ changes: (NSAnimationContext) -> Void, completionHandler: (() -> Void)? = nil) {
        changes(NSAnimationContext())
        completionHandler?()
    }
}
#endif
