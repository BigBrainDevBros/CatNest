#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 小狗面板要显示的东西
struct DogPanelInfo {
    var name: String
    var summary: String         // "柴犬 · 赤色"
    var traitLine: String       // "忠诚、好奇 · 技能 2/5"
    var portrait: CGImage?
    var walkNeed: Double        // 想出门（0...1）
    var fullness: Double        // 饱食度（0...1）
    var play: Double            // 玩耍度（0...1）
    var hygiene: Double         // 蓬松度/毛发（0...1）
    var energy: Double          // 精力（0...1）
    var mood: Double
    var bond: Double            // 0...100
    var walksLine: String       // "散过 3 次步 · 上次：2 小时前"
    var careLine: String        // "来家里 30 天 · 零食 5 次 · 梳毛 2 次"
    var friendLine: String?     // "好朋友：团子"
    var canWalk: Bool           // 不在散步中
    var errands: Set<PetErrand> = []    // 去玩 / 回家 / 游乐屋：现在能点哪几个
    var canCare = true          // 能喂食、梳毛、揉肚、训练
    var isVisitor = false       // 送走后回来做客的狗："带它去散步"变成"接回家"
    var canGiveAway = false     // 能不能送给新家
    var canTakeBack = false     // 做客的狗能不能接回家（狗满 4 只就不行）
}

/// 右键小狗弹出的面板：头像、名字、性格技能、多维状态和互动照顾按钮。
@MainActor
final class DogPanelController: NSObject {
    var infoProvider: (@MainActor () -> DogPanelInfo?)?
    var onWalk: (@MainActor () -> Void)?
    var onFeed: (@MainActor () -> Void)?
    var onBrush: (@MainActor () -> Void)?
    var onBellyRub: (@MainActor () -> Void)?
    var onTrick: (@MainActor () -> Void)?
    var onRename: (@MainActor () -> Void)?
    var onGiveAway: (@MainActor () -> Void)?
    var onTakeBack: (@MainActor () -> Void)?
    var onErrand: (@MainActor (PetErrand) -> Void)?

    private let panel: PetPanel
    private let view: DogPanelView
    private var timer: Timer?
    private var monitors: [Any] = []

    override init() {
        view = DogPanelView(frame: NSRect(origin: .zero, size: DogPanelView.size))
        panel = PetPanel(size: DogPanelView.size, level: PetPanel.Layer.menu)
        super.init()
        panel.contentView = view
        panel.ignoresMouseEvents = false
        panel.hasShadow = true
        view.onButton = { [unowned self] b in
            switch b {
            case .walk:
                self.close()
                self.onWalk?()
            case .feed:
                self.onFeed?()
                self.refresh()
            case .brush:
                self.onBrush?()
                self.refresh()
            case .bellyRub:
                self.onBellyRub?()
                self.refresh()
            case .trick:
                self.onTrick?()
                self.refresh()
            case .rename:
                self.close()
                self.onRename?()
            case .giveAway:
                self.close()                    // 先关面板，再弹确认框
                self.onGiveAway?()
            case .takeBack:
                self.onTakeBack?()
                self.refresh()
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
        let size = DogPanelView.size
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

/// 面板的样子。isFlipped = true：原点在左上角、y 向下
final class DogPanelView: NSView {
    enum Button: Equatable { case walk, feed, brush, bellyRub, trick, rename, giveAway, takeBack, errand(PetErrand), close }

    static let size = NSSize(width: 332, height: 416 + ErrandRow.extra)
    var info: DogPanelInfo? { didSet { needsDisplay = true } }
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
        static let muted = NSColor(rgb: 0xE4D3B6)
        static let walk = NSColor(rgb: 0x79C25B)
        static let hunger = NSColor(rgb: 0xE88D48)
        static let energy = NSColor(rgb: 0xE8B923)
        static let mood = NSColor(rgb: 0xF58DA6)
        static let play = NSColor(rgb: 0x5AA9E6)
        static let coat = NSColor(rgb: 0xB28DFF)
        static let bond = NSColor(rgb: 0xFF5C7C)
        static let barBack = NSColor(rgb: 0xE9D6B4)
    }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var closeRect: NSRect { NSRect(x: bounds.width - 33, y: 12, width: 21, height: 21) }

    private var careRowY: CGFloat { bounds.height - pad - 76 }
    private var errandRow: ErrandRow { ErrandRow(x: pad, y: careRowY - ErrandRow.extra, width: bounds.width - pad * 2) }
    private var careButtonW: CGFloat { (bounds.width - pad * 2 - 18) / 4 }
    private var feedRect: NSRect { NSRect(x: pad, y: careRowY, width: careButtonW, height: 32) }
    private var brushRect: NSRect { NSRect(x: pad + (careButtonW + 6), y: careRowY, width: careButtonW, height: 32) }
    private var bellyRect: NSRect { NSRect(x: pad + (careButtonW + 6) * 2, y: careRowY, width: careButtonW, height: 32) }
    private var trickRect: NSRect { NSRect(x: pad + (careButtonW + 6) * 3, y: careRowY, width: careButtonW, height: 32) }

    // 最下面一排：[带它去散步] [改名] [送给新家]；做客的狗只有一个长长的 [接回家]
    private var bottomY: CGFloat { bounds.height - pad - 36 }
    private let smallW: CGFloat = 78
    private var walkRect: NSRect { NSRect(x: pad, y: bottomY, width: bounds.width - pad * 2 - (smallW + 6) * 2, height: 34) }
    private var renameRect: NSRect { NSRect(x: bounds.width - pad - smallW * 2 - 6, y: bottomY, width: smallW, height: 34) }
    private var giveAwayRect: NSRect { NSRect(x: bounds.width - pad - smallW, y: bottomY, width: smallW, height: 34) }
    private var takeBackRect: NSRect { NSRect(x: pad, y: bottomY, width: bounds.width - pad * 2, height: 34) }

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
        text(info.traitLine, x: box.maxX + 12, y: pad + 44, size: 11, weight: .medium, color: C.accentDark)

        // 七条状态
        var y = box.maxY + 14
        let rows: [(String, Double, NSColor)] = [
            (L10n.tr("Walk", "想出门", "想出門"), info.walkNeed, C.walk),
            (L10n.tr("Full", "饱食", "飽食"), info.fullness, C.hunger),
            (L10n.tr("Energy", "精力", "精力"), info.energy, C.energy),
            (L10n.tr("Mood", "心情", "心情"), info.mood, C.mood),
            (L10n.tr("Play", "玩耍", "玩耍"), info.play, C.play),
            (L10n.tr("Coat", "毛发", "毛髮"), info.hygiene, C.coat),
            (L10n.tr("Bond", "亲密", "親密"), info.bond / 100, C.bond),
        ]
        for (label, value, color) in rows {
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
        text(info.walksLine, x: pad, y: y + 2, size: 11.5, weight: .medium, color: C.sub)
        text(info.careLine, x: pad, y: y + 20, size: 11.5, weight: .medium, color: C.sub)
        if let friendLine = info.friendLine {
            text(friendLine, x: pad, y: y + 38, size: 11.5, weight: .medium, color: C.accentDark)
        }

        var down: PetErrand?
        if case .errand(let e)? = pressed { down = e }
        errandRow.draw(enabled: info.errands, pressed: down)

        // 照顾互动按钮
        drawButton(feedRect, L10n.tr("Treat", "喂食", "餵食"), enabled: info.canCare, down: pressed == .feed, fontSize: 11.5)
        drawButton(brushRect, L10n.tr("Brush", "梳毛", "梳毛"), enabled: info.canCare, down: pressed == .brush, fontSize: 11.5)
        drawButton(bellyRect, L10n.tr("Belly", "揉肚", "揉肚"), enabled: info.canCare, down: pressed == .bellyRub, fontSize: 11.5)
        drawButton(trickRect, L10n.tr("Trick", "训练", "訓練"), enabled: info.canCare, down: pressed == .trick, fontSize: 11.5)

        // 底部按钮
        if info.isVisitor {
            drawButton(takeBackRect, info.canTakeBack ? L10n.tr("🏠 Take It Back", "🏠 接回家", "🏠 接回家")
                                                      : L10n.tr("🏠 Home is full (4 dogs)", "🏠 家里满啦（狗最多 4 只）", "🏠 家裡滿啦（狗最多 4 隻）"),
                       enabled: info.canTakeBack, down: pressed == .takeBack, fontSize: 13)
            return
        }
        let walkTitle: String = info.canWalk ? L10n.tr("Go for a walk", "带它去散步", "帶牠去散步")
                                             : L10n.tr("Out on a walk...", "正在散步...", "正在散步...")
        drawButton(walkRect, walkTitle, enabled: info.canWalk, down: pressed == .walk, fontSize: 13)
        drawButton(renameRect, L10n.tr("Rename", "改名", "改名"), enabled: true, down: pressed == .rename, fontSize: 13)
        drawButton(giveAwayRect, L10n.tr("Give Away", "送给新家", "送給新家"), enabled: info.canGiveAway,
                   down: pressed == .giveAway, fontSize: 12)
    }

    private func drawButton(_ r: NSRect, _ label: String, enabled: Bool, down: Bool, fontSize: CGFloat = 13) {
        fillCut(r, C.outline)
        let inner = r.insetBy(dx: u, dy: u)
        inner.paint(!enabled ? C.muted : (down ? C.buttonDown : C.button))
        if !down { NSRect(x: inner.minX, y: inner.maxY - u, width: inner.width, height: u).paint(C.buttonShade) }
        let t = NSAttributedString(string: label, attributes: [.font: InfoPanelView.font(fontSize, .bold), .foregroundColor: enabled ? C.text : C.sub])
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
        if let e = errandRow.errand(at: p, enabled: info.errands) { return .errand(e) }
        if info.canCare {
            if feedRect.contains(p) { return .feed }
            if brushRect.contains(p) { return .brush }
            if bellyRect.contains(p) { return .bellyRub }
            if trickRect.contains(p) { return .trick }
        }
        if info.isVisitor {
            return info.canTakeBack && takeBackRect.contains(p) ? .takeBack : nil
        }
        if info.canWalk && walkRect.contains(p) { return .walk }
        if renameRect.contains(p) { return .rename }
        if info.canGiveAway && giveAwayRect.contains(p) { return .giveAway }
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
