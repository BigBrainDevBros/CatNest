#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 鱼缸面板要显示的东西
struct AquariumPanelInfo {
    struct Row {
        var id: UUID
        var name: String
        var species: String         // "金鱼"
        var icon: CGImage?
    }
    var title: String               // "鱼缸 Lv 2"
    var countLine: String           // "住了 3/5 只"
    var rows: [Row]                 // 最多 8 只
}

/// 右键鱼缸弹出的面板：里面每只小动物（点一只打开它的卡片），还有"撒鱼食"、"商店"、"隐藏"三个按钮。
@MainActor
final class AquariumPanelController: NSObject {
    var infoProvider: (@MainActor () -> AquariumPanelInfo?)?
    var onFeed: (@MainActor () -> Void)?
    var onShop: (@MainActor () -> Void)?
    var onHide: (@MainActor () -> Void)?
    var onOpen: (@MainActor (UUID) -> Void)?

    private let panel: PetPanel
    private let view: AquariumPanelView
    private var monitors: [Any] = []

    override init() {
        view = AquariumPanelView(frame: NSRect(origin: .zero, size: AquariumPanelView.size))
        panel = PetPanel(size: AquariumPanelView.size, level: PetPanel.Layer.menu)
        super.init()
        panel.contentView = view
        panel.ignoresMouseEvents = false
        panel.hasShadow = true
        view.onButton = { [unowned self] b in
            switch b {
            case .feed:
                self.onFeed?()
                self.refresh()
            case .shop:
                self.close()
                self.onShop?()
            case .hide:
                self.close()
                self.onHide?()
            case .open(let i):
                guard let rows = self.view.info?.rows, i < rows.count else { return }
                let id = rows[i].id
                self.close()
                self.onOpen?(id)
            case .close:
                self.close()
            }
        }
    }

    var isVisible: Bool { panel.isVisible }

    /// 放在鱼缸上方，放不下就放下面
    func show(near anchor: CGRect) {
        refresh()
        let size = AquariumPanelView.size
        let vf = (NSScreen.screens.first { $0.frame.contains(CGPoint(x: anchor.midX, y: anchor.midY)) }
                  ?? NSScreen.screens.first)?.visibleFrame ?? .zero
        var y = anchor.maxY + 8
        if y + size.height > vf.maxY { y = anchor.minY - size.height - 8 }
        let x = clamp(anchor.midX - size.width / 2, vf.minX + 8, vf.maxX - size.width - 8)
        y = clamp(y, vf.minY + 8, vf.maxY - size.height - 8)
        panel.setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))
        if !panel.isVisible { panel.orderFrontRegardless() }
        guard monitors.isEmpty else { return }
        // 点到别的地方就关掉
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] event in
            MainActor.assumeIsolated {
                if event.window !== self?.panel { self?.close() }
            }
            return event
        }) { monitors.append(m) }
    }

    func refresh() {
        view.info = infoProvider?()
        if view.info == nil { close() }
    }

    func close() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
    }

    deinit { monitors.forEach(NSEvent.removeMonitor) }
}

/// 面板的样子（和小狗面板一样的木框 + 纸张）。isFlipped = true：原点在左上角、y 向下
final class AquariumPanelView: NSView {
    enum Button: Equatable { case feed, shop, hide, open(Int), close }

    static let size = NSSize(width: 384, height: 300)
    static let maxRows = 8
    var info: AquariumPanelInfo? { didSet { needsDisplay = true } }
    var onButton: ((Button) -> Void)?

    private let u: CGFloat = 3
    private let pad: CGFloat = 18
    private let rowH: CGFloat = 40
    private let rowGap: CGFloat = 6
    private var pressed: Button?

    private enum C {
        static let outline = NSColor(rgb: 0x2B2228)
        static let wood = NSColor(rgb: 0xB07A4F)
        static let woodLight = NSColor(rgb: 0xD29A68)
        static let paper = NSColor(rgb: 0xFFF4DF)
        static let paperDark = NSColor(rgb: 0xF1DDB9)
        static let water = NSColor(rgb: 0xCDEFFA)
        static let text = NSColor(rgb: 0x4A3020)
        static let sub = NSColor(rgb: 0x93714F)
        static let accentDark = NSColor(rgb: 0xC46F2A)
        static let button = NSColor(rgb: 0xFFE2A8)
        static let buttonDown = NSColor(rgb: 0xF2C97A)
        static let buttonShade = NSColor(rgb: 0xE5B565)
        static let flash = NSColor(rgb: 0xFFF0CF)
    }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: 排版

    private var closeRect: NSRect { NSRect(x: bounds.width - 33, y: 12, width: 21, height: 21) }
    private var colW: CGFloat { ((bounds.width - pad * 2 - 8) / 2).rounded(.down) }

    /// 第 i 只的小卡片：两列，从上到下
    private func rowRect(_ i: Int) -> NSRect {
        let col = CGFloat(i / 4), line = CGFloat(i % 4)
        return NSRect(x: pad + col * (colW + 8), y: 62 + line * (rowH + rowGap), width: colW, height: rowH)
    }

    private var bottomY: CGFloat { bounds.height - pad - 34 }
    private var feedRect: NSRect { NSRect(x: pad, y: bottomY, width: (bounds.width - pad * 2 - 16) * 0.44, height: 34) }
    private var smallW: CGFloat { (bounds.width - pad * 2 - 16 - feedRect.width) / 2 }
    private var shopRect: NSRect { NSRect(x: feedRect.maxX + 8, y: bottomY, width: smallW, height: 34) }
    private var hideRect: NSRect { NSRect(x: shopRect.maxX + 8, y: bottomY, width: smallW, height: 34) }

    // MARK: 画

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.imageInterpolation = .none
        let b = bounds
        fillCut(b, C.outline)
        fillCut(b.insetBy(dx: u, dy: u), C.wood)
        NSRect(x: b.minX + 2 * u, y: b.minY + u, width: b.width - 4 * u, height: u).paint(C.woodLight)
        fillCut(b.insetBy(dx: 3 * u, dy: 3 * u), C.paper)
        drawClose()
        guard let info else { return }

        text(info.title, x: pad, y: pad - 2, width: b.width - pad * 2 - 30, size: 19, weight: .bold, color: C.text)
        text(info.countLine, x: pad, y: pad + 22, width: b.width - pad * 2, size: 11.5, weight: .medium, color: C.sub)

        if info.rows.isEmpty {
            let msg = L10n.tr("The tank is empty for now.\nAdopt a fish friend in the shop!",
                              "鱼缸里还空空的\n去商店领一位水里的小朋友吧",
                              "魚缸裡還空空的\n去商店領一位水裡的小朋友吧")
            text(msg, x: pad, y: 100, width: b.width - pad * 2, size: 13, weight: .medium, color: C.sub, lines: 2)
        }
        for (i, row) in info.rows.prefix(Self.maxRows).enumerated() { drawRow(row, i) }

        drawButton(feedRect, L10n.tr("Sprinkle Food", "撒鱼食", "撒魚食"), down: pressed == .feed)
        drawButton(shopRect, L10n.tr("Shop", "商店", "商店"), down: pressed == .shop)
        drawButton(hideRect, PetErrand.hide.title, down: pressed == .hide)
    }

    private func drawRow(_ row: AquariumPanelInfo.Row, _ i: Int) {
        let r = rowRect(i)
        let down = pressed == .open(i)
        fillCut(r, C.outline)
        fillCut(r.insetBy(dx: u, dy: u), down ? C.flash : C.paperDark)
        // 左边一小块水，动物的图放在里面
        let box = NSRect(x: r.minX + 2 * u, y: r.minY + 2 * u, width: 48, height: r.height - 4 * u)
        box.paint(C.water)
        if let img = row.icon {
            let w = CGFloat(img.width), h = CGFloat(img.height)
            let k: CGFloat = (w * 2 <= box.width - 2 && h * 2 <= box.height - 2) ? 2 : 1
            let ir = NSRect(x: (box.midX - w * k / 2).rounded(), y: (box.midY - h * k / 2).rounded(), width: w * k, height: h * k)
            NSImage(cgImage: img, size: ir.size).draw(in: ir, from: .zero, operation: .sourceOver, fraction: 1,
                                                     respectFlipped: true, hints: [.interpolation: NSNumber(value: NSImageInterpolation.none.rawValue)])
        }
        let left = box.maxX + 8
        let w = r.maxX - u - 4 - left
        text(row.name, x: left, y: r.minY + 4, width: w, size: InfoPanelView.fitSize(row.name, 13, .bold, min: 10, width: w), weight: .bold, color: C.text)
        text(row.species, x: left, y: r.minY + 21, width: w, size: 10.5, weight: .medium, color: C.sub)
    }

    private func drawButton(_ r: NSRect, _ label: String, down: Bool) {
        fillCut(r, C.outline)
        let inner = r.insetBy(dx: u, dy: u)
        inner.paint(down ? C.buttonDown : C.button)
        if !down { NSRect(x: inner.minX, y: inner.maxY - u, width: inner.width, height: u).paint(C.buttonShade) }
        let t = NSAttributedString(string: label, attributes: [.font: InfoPanelView.font(13, .bold), .foregroundColor: C.text])
        let s = t.size()
        t.draw(at: NSPoint(x: r.midX - s.width / 2, y: r.midY - s.height / 2 + (down ? 1 : -1.5)))
    }

    private func drawClose() {
        let r = closeRect
        let color = pressed == .close ? C.accentDark : C.sub
        for i in 1...5 {
            NSRect(x: r.minX + CGFloat(i) * u, y: r.minY + CGFloat(i) * u, width: u, height: u).paint(color)
            NSRect(x: r.minX + CGFloat(6 - i) * u, y: r.minY + CGFloat(i) * u, width: u, height: u).paint(color)
        }
    }

    private func text(_ s: String, x: CGFloat, y: CGFloat, width: CGFloat, size: CGFloat, weight: NSFont.Weight,
                      color: NSColor, lines: Int = 1) {
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = lines == 1 ? .byTruncatingTail : .byWordWrapping
        let height = (size + 8) * CGFloat(lines)
        NSAttributedString(string: s, attributes: [.font: InfoPanelView.font(size, weight), .foregroundColor: color, .paragraphStyle: para])
            .draw(with: NSRect(x: x, y: y, width: max(20, width), height: height),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    private func fillCut(_ r: NSRect, _ color: NSColor) {
        color.setFill()
        NSRect(x: r.minX + u, y: r.minY, width: r.width - 2 * u, height: r.height).fill()
        NSRect(x: r.minX, y: r.minY + u, width: r.width, height: r.height - 2 * u).fill()
    }

    // MARK: 鼠标

    private func button(at p: NSPoint) -> Button? {
        if closeRect.insetBy(dx: -4, dy: -4).contains(p) { return .close }
        if feedRect.contains(p) { return .feed }
        if shopRect.contains(p) { return .shop }
        if hideRect.contains(p) { return .hide }
        let n = min(info?.rows.count ?? 0, Self.maxRows)
        for i in 0..<n where rowRect(i).contains(p) { return .open(i) }
        return nil
    }

    override func mouseDown(with event: NSEvent) {
        pressed = button(at: convert(event.locationInWindow, from: nil))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        let b = button(at: convert(event.locationInWindow, from: nil))
        let was = pressed
        pressed = nil
        needsDisplay = true
        if let b, b == was { onButton?(b) }
    }

    override func rightMouseDown(with event: NSEvent) {}
}
