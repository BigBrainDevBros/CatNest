#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 蛇面板要显示的东西
struct SnakePanelInfo {
    var name: String
    var summary: String         // "玉米蛇 · 很开心"
    var line: String            // "领养于 3 天前 · 喂过 5 次零食"
    var countLine: String       // "家里的蛇：2/3"
    var note: String?           // 最下面一两行小字（老虎的提示、水生动物的介绍）
    var portrait: CGImage?
    // 水生动物没有这三个数，也不能叫它去哪：nil = 不画
    var mood: Double?           // 0...1
    var fullness: Double?       // 0...1
    var bond: Double?           // 0...100
    var errands: Set<PetErrand>?        // 去玩 / 回家 / 游乐屋：现在能点哪几个
    var feedTitle = L10n.tr("Treat", "喂零食", "餵零食")
    var petTitle = L10n.tr("Pet", "摸摸", "摸摸")
}

/// 右键蛇弹出的面板：头像、名字、品种、心情 / 饱腹 / 亲密，喂零食、摸摸、改名
@MainActor
final class SnakePanelController: NSObject {
    var infoProvider: (@MainActor () -> SnakePanelInfo?)?
    var onFeed: (@MainActor () -> Void)?
    var onPet: (@MainActor () -> Void)?
    var onRename: (@MainActor () -> Void)?
    var onErrand: (@MainActor (PetErrand) -> Void)?

    private let panel: PetPanel
    private let view: SnakePanelView
    private var timer: Timer?
    private var monitors: [Any] = []

    init(size: NSSize = SnakePanelView.size) {
        view = SnakePanelView(frame: NSRect(origin: .zero, size: size))
        panel = PetPanel(size: size, level: PetPanel.Layer.menu)
        super.init()
        panel.contentView = view
        panel.ignoresMouseEvents = false
        panel.hasShadow = true
        view.onButton = { [unowned self] b in
            switch b {
            case .feed:
                self.onFeed?()
                self.refresh()
            case .pet:
                self.onPet?()
                self.refresh()
            case .rename:
                self.close()
                self.onRename?()
            case .errand(let e):
                self.close()                    // 关掉面板，看着它走过去
                self.onErrand?(e)
            case .close:
                self.close()
            }
        }
    }

    var isVisible: Bool { panel.isVisible }

    func show(near anchor: CGRect) {
        refresh()
        let size = view.bounds.size
        let vf = (NSScreen.screens.first { $0.frame.contains(CGPoint(x: anchor.midX, y: anchor.midY)) }
                  ?? NSScreen.screens.first)?.visibleFrame ?? .zero
        var y = anchor.maxY + 8
        if y + size.height > vf.maxY { y = anchor.minY - size.height - 8 }
        let x = clamp(anchor.midX - size.width / 2, vf.minX + 8, vf.maxX - size.width - 8)
        y = clamp(y, vf.minY + 8, vf.maxY - size.height - 8)
        panel.setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))
        if !panel.isVisible { panel.orderFrontRegardless() }
        guard monitors.isEmpty else { return }
        timer = makeTimer(1, tolerance: 0.2) { [unowned self] in self.refresh() }     // 状态、能点的按钮会变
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
        timer?.invalidate()
        timer = nil
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
    }

    deinit {
        timer?.invalidate()
        monitors.forEach(NSEvent.removeMonitor)
    }
}

/// 面板的样子（和小狗面板一样的木框 + 纸张）。isFlipped = true：原点在左上角、y 向下
final class SnakePanelView: NSView {
    enum Button: Equatable { case feed, pet, rename, errand(PetErrand), close }

    static let size = NSSize(width: 300, height: 262 + ErrandRow.extra)
    static let aquaSize = NSSize(width: 300, height: 212)      // 水生动物的卡片：没有状态条和那排按钮
    var info: SnakePanelInfo? { didSet { needsDisplay = true } }
    var onButton: ((Button) -> Void)?

    private let u: CGFloat = 3
    private let pad: CGFloat = 18
    private var pressed: Button?

    private enum C {
        static let outline = NSColor(rgb: 0x2B2228)
        static let wood = NSColor(rgb: 0xB07A4F)
        static let woodLight = NSColor(rgb: 0xD29A68)
        static let paper = NSColor(rgb: 0xFFF4DF)
        static let paperDark = NSColor(rgb: 0xF1DDB9)
        static let text = NSColor(rgb: 0x4A3020)
        static let sub = NSColor(rgb: 0x93714F)
        static let accentDark = NSColor(rgb: 0xC46F2A)
        static let button = NSColor(rgb: 0xFFE2A8)
        static let buttonDown = NSColor(rgb: 0xF2C97A)
        static let buttonShade = NSColor(rgb: 0xE5B565)
        static let mood = NSColor(rgb: 0x79C25B)
        static let hunger = NSColor(rgb: 0xE88D48)
        static let bond = NSColor(rgb: 0xFF5C7C)
        static let barBack = NSColor(rgb: 0xE9D6B4)
    }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var closeRect: NSRect { NSRect(x: bounds.width - 33, y: 12, width: 21, height: 21) }
    private var buttonY: CGFloat { bounds.height - pad - 36 }
    private var buttonW: CGFloat { (bounds.width - pad * 2 - 12) / 3 }
    private var errandRow: ErrandRow { ErrandRow(x: pad, y: buttonY - ErrandRow.extra, width: bounds.width - pad * 2) }
    private var feedRect: NSRect { NSRect(x: pad, y: buttonY, width: buttonW, height: 34) }
    private var petRect: NSRect { NSRect(x: pad + buttonW + 6, y: buttonY, width: buttonW, height: 34) }
    private var renameRect: NSRect { NSRect(x: pad + (buttonW + 6) * 2, y: buttonY, width: buttonW, height: 34) }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.imageInterpolation = .none
        let b = bounds
        fillCut(b, C.outline)
        fillCut(b.insetBy(dx: u, dy: u), C.wood)
        NSRect(x: b.minX + 2 * u, y: b.minY + u, width: b.width - 4 * u, height: u).paint(C.woodLight)
        fillCut(b.insetBy(dx: 3 * u, dy: 3 * u), C.paper)
        drawClose()
        guard let info else { return }

        // 头像
        let box = NSRect(x: pad, y: pad, width: 62, height: 62)
        fillCut(box, C.outline)
        fillCut(box.insetBy(dx: u, dy: u), C.paperDark)
        if let img = info.portrait {
            let w = CGFloat(img.width), h = CGFloat(img.height)
            let k: CGFloat = (w * 2 <= 56 && h * 2 <= 56) ? 2 : 1
            let r = NSRect(x: (box.midX - w * k / 2).rounded(), y: (box.maxY - u - 2 - h * k).rounded(), width: w * k, height: h * k)
            NSImage(cgImage: img, size: r.size).draw(in: r, from: .zero, operation: .sourceOver, fraction: 1,
                                                    respectFlipped: true, hints: [.interpolation: NSNumber(value: NSImageInterpolation.none.rawValue)])
        }
        text(info.name, x: box.maxX + 12, y: pad + 2, size: 19, weight: .bold, color: C.text)
        text(info.summary, x: box.maxX + 12, y: pad + 26, size: 12, weight: .medium, color: C.sub)
        text(info.countLine, x: box.maxX + 12, y: pad + 44, size: 11, weight: .medium, color: C.accentDark)

        // 三条状态（水生动物没有）
        var y = box.maxY + 14
        let rows: [(String, Double?, NSColor)] = [
            (L10n.tr("Mood", "心情", "心情"), info.mood, C.mood),
            (L10n.tr("Full", "饱腹", "飽腹"), info.fullness, C.hunger),
            (L10n.tr("Bond", "亲密", "親密"), info.bond.map { $0 / 100 }, C.bond),
        ]
        for (label, amount, color) in rows {
            guard let value = amount else { continue }
            text(label, x: pad, y: y, size: 12, weight: .bold, color: C.text)
            let bar = NSRect(x: pad + 64, y: y + 3, width: bounds.width - pad * 2 - 64 - 40, height: 12)
            fillCut(bar, C.outline)
            fillCut(bar.insetBy(dx: u, dy: u), C.barBack)
            let inner = bar.insetBy(dx: u, dy: u)
            let w = (inner.width * CGFloat(min(max(value, 0), 1)) / u).rounded() * u
            if w > 0 { NSRect(x: inner.minX, y: inner.minY, width: w, height: inner.height).paint(color) }
            let percent = NSAttributedString(string: "\(Int((min(max(value, 0), 1) * 100).rounded()))%",
                                             attributes: [.font: InfoPanelView.font(11, .bold), .foregroundColor: C.text])
            percent.draw(at: NSPoint(x: bounds.width - pad - percent.size().width, y: y + 1))
            y += 23
        }
        text(info.line, x: pad, y: y + 2, size: 11.5, weight: .medium, color: C.sub)
        if let note = info.note {
            NSAttributedString(string: note, attributes: [.font: InfoPanelView.font(11, .medium), .foregroundColor: C.accentDark])
                .draw(with: NSRect(x: pad, y: y + 21, width: bounds.width - pad * 2, height: errandRow.y - y - 24 + (info.errands == nil ? ErrandRow.extra : 0)),
                      options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        }

        var down: PetErrand?
        if case .errand(let e)? = pressed { down = e }
        if let errands = info.errands { errandRow.draw(enabled: errands, pressed: down) }
        drawButton(feedRect, info.feedTitle, down: pressed == .feed)
        drawButton(petRect, info.petTitle, down: pressed == .pet)
        drawButton(renameRect, L10n.tr("Rename", "改名", "改名"), down: pressed == .rename)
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

    private func text(_ s: String, x: CGFloat, y: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        let one = NSMutableParagraphStyle()
        one.lineBreakMode = .byTruncatingTail
        NSAttributedString(string: s, attributes: [.font: InfoPanelView.font(size, weight), .foregroundColor: color, .paragraphStyle: one])
            .draw(with: NSRect(x: x, y: y, width: bounds.width - x - 36, height: size + 8),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    private func fillCut(_ r: NSRect, _ color: NSColor) {
        color.setFill()
        NSRect(x: r.minX + u, y: r.minY, width: r.width - 2 * u, height: r.height).fill()
        NSRect(x: r.minX, y: r.minY + u, width: r.width, height: r.height - 2 * u).fill()
    }

    private func button(at p: NSPoint) -> Button? {
        if closeRect.insetBy(dx: -4, dy: -4).contains(p) { return .close }
        guard let info else { return nil }
        if let errands = info.errands, let e = errandRow.errand(at: p, enabled: errands) { return .errand(e) }
        if feedRect.contains(p) { return .feed }
        if petRect.contains(p) { return .pet }
        if renameRect.contains(p) { return .rename }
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
