#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

// 开局"选第一只动物"的面板：四张大卡片（猫、狗、蛇、鱼缸），点一张选中，再点下面的按钮确认。
// 和信息面板一样是 PetPanel + 自己画的 NSView，所以 Mac 和 Windows（WinKit）用同一份代码。

/// 蛇和鱼缸的小像素画（卡片头像、没有猫时信息面板的头像）。
/// 真正在桌面上的蛇和鱼缸由 Snake.swift、Aquarium.swift 画，这里只是两张小图标。
enum StarterArt {
    /// 盘成一团、抬着头的小蛇（借用树叶、草地的颜料）
    static func snake(base: Palette) -> CGImage? {
        var g = PixelGrid(width: 26, height: 17)
        // 下面一圈、上面一圈：两个扁扁的椭圆。上面那圈单独描边，两圈之间就有一条线
        var low = Part()
        low.ellipse(cx: 11.5, cy: 3.5, rx: 9.5, ry: 2.6) { x, y in
            y <= 1 ? .grassLight : (y == 4 && x % 4 == 1 ? .leafDark : .leaf)
        }
        g.stamp(low, outline: .silhouette)
        var high = Part()
        high.ellipse(cx: 10.5, cy: 7.5, rx: 6.5, ry: 2.2) { x, y in
            y <= 6 ? .grassLight : (y == 8 && x % 4 == 3 ? .leafDark : .leaf)
        }
        g.stamp(high, outline: .full)
        // 脖子：从上面那圈的右边弯上去
        var neck = Part()
        neck.ellipse(cx: 15.5, cy: 9.8, rx: 1.6, ry: 1.6) { _, _ in .leaf }
        neck.ellipse(cx: 16.5, cy: 11.6, rx: 1.5, ry: 1.6) { _, _ in .leaf }
        g.stamp(neck, outline: .silhouette)
        // 头：圆圆的，单独描一圈边，这样和脖子之间有一条线
        var head = Part()
        head.ellipse(cx: 18.5, cy: 13.2, rx: 3.2, ry: 2.1) { _, y in y <= 12 ? .grassLight : .leaf }
        g.stamp(head, outline: .full)
        g[19, 14] = .eye
        g[20, 12] = .blush
        // 分叉的小舌头
        g[22, 12] = .tongue
        g[23, 12] = .tongue
        g[24, 13] = .tongue
        g[24, 11] = .tongue
        return g.makeCroppedImage(palette: base)?.image
    }

    /// 小鱼缸：木头底座、水、沙子、水草、两条小金鱼和几个泡泡
    static func tank(base: Palette) -> CGImage? {
        var g = PixelGrid(width: 30, height: 23)
        var box = Part()
        box.rect(2, 2, 27, 19, .bubble)                 // 水
        g.stamp(box, outline: .full)
        for x in 2...27 {
            g[x, 2] = .dirt                              // 沙子
            g[x, 3] = x % 3 == 0 ? .dirtDark : .dirt
            g[x, 19] = .bubbleShine                      // 水面的亮光
            g[x, 18] = x % 5 == 1 ? .bubbleShine : .bubble
        }
        // 水草
        for y in 4...13 { g[6 + (y % 3 == 0 ? 1 : 0), y] = y % 2 == 0 ? .leaf : .leafDark }
        for y in 4...9 { g[9, y] = .leaf }
        g[8, 8] = .leafDark
        g[10, 6] = .leafDark
        // 两条小金鱼（各自描边，像贴纸一样立在水里）
        var fishA = Part()
        fishA.ellipse(cx: 16, cy: 11, rx: 2.6, ry: 1.7) { _, y in y <= 10 ? .fishLight : .fishOrange }
        fishA.add(12, 12, .fishOrange); fishA.add(12, 10, .fishOrange); fishA.add(13, 11, .fishOrange)
        g.stamp(fishA, outline: .full)
        g[17, 12] = .eye
        var fishB = Part()
        fishB.ellipse(cx: 22, cy: 6.5, rx: 2.1, ry: 1.4) { _, y in y <= 6 ? .fishLight : .fishOrange }
        fishB.add(25, 7, .fishOrange); fishB.add(25, 5, .fishOrange); fishB.add(24, 6, .fishOrange)
        g.stamp(fishB, outline: .full)
        g[21, 7] = .eye
        // 泡泡
        g[18, 14] = .bubbleShine
        g[19, 16] = .bubbleShine
        g[23, 10] = .bubbleShine
        // 木头底座和盖子
        var wood = Part()
        wood.rect(1, 0, 28, 1, .wood)
        wood.rect(1, 20, 28, 21, .woodDark)
        g.stamp(wood, outline: .full)
        return g.makeCroppedImage(palette: base)?.image
    }

    /// 猫的头像：坐着的小奶猫（和真正领回家的那只同一个毛色）
    static func cat(coat: Coat) -> CGImage? {
        CatArtist(coat: coat, dims: LifeStage.kitten.dims).draw(SpriteKey(pose: .sit))
            .makeCroppedImage(palette: Palette(coat: coat))?.image
    }
}

/// 选择面板。只在全新存档时弹一次（--debug-starter 可以随时看）
@MainActor
final class StarterPickerController: NSObject {
    var onChoose: (@MainActor (StarterPet) -> Void)?

    private let panel: PetPanel
    private let view: StarterPickerView

    init(roll: StarterRoll, base: Palette) {
        view = StarterPickerView(frame: NSRect(origin: .zero, size: StarterPickerView.size))
        panel = PetPanel(size: StarterPickerView.size, level: PetPanel.Layer.menu)
        super.init()
        view.roll = roll
        view.portraits = [
            .cat: StarterArt.cat(coat: roll.catCoat),
            .dog: DogArtBook(look: roll.dogLook, base: base).portrait(),
            .snake: StarterArt.snake(base: base),
            .aquarium: StarterArt.tank(base: base),
            .tiger: TigerArtBook(base: base).portrait(),
        ]
        panel.contentView = view
        panel.ignoresMouseEvents = false
        panel.hasShadow = true
        view.onConfirm = { [unowned self] pet in self.onChoose?(pet) }
    }

    var isVisible: Bool { panel.isVisible }

    /// 摆在主屏幕正中间
    func show() {
        let size = StarterPickerView.size
        let vf = NSScreen.screens.first?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        let x = (vf.midX - size.width / 2).rounded()
        let y = (vf.midY - size.height / 2 + 40).rounded()
        panel.setFrameOrigin(NSPoint(x: x, y: y))
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            panel.animator().alphaValue = 1
        }
    }

    func close() {
        panel.orderOut(nil)
    }
}

/// 面板的样子：木框 + 奶油色纸张，四张卡片，底下一个大按钮。isFlipped = true：原点在左上角
final class StarterPickerView: NSView {
    static let size = NSSize(width: 612, height: 404)
    /// 鱼缸不再是开局选项（老存档里的鱼缸照样在）；第四张换成小老虎
    static let order: [StarterPet] = [.cat, .dog, .snake, .tiger]

    var roll: StarterRoll? { didSet { needsDisplay = true } }
    var portraits: [StarterPet: CGImage?] = [:] { didSet { needsDisplay = true } }
    private(set) var selected: StarterPet? { didSet { needsDisplay = true } }
    var onConfirm: ((StarterPet) -> Void)?

    private enum Hit: Equatable { case card(StarterPet), confirm }
    private var hover: Hit?
    private var pressed: Hit?

    private let u: CGFloat = 3
    private let pad: CGFloat = 24

    private enum C {
        static let outline = NSColor(rgb: 0x2B2228)
        static let wood = NSColor(rgb: 0xB07A4F)
        static let woodLight = NSColor(rgb: 0xD29A68)
        static let paper = NSColor(rgb: 0xFFF4DF)
        static let paperDark = NSColor(rgb: 0xF1DDB9)
        static let card = NSColor(rgb: 0xFFFBF2)
        static let cardHover = NSColor(rgb: 0xFFF1D6)
        static let cardPicked = NSColor(rgb: 0xFFE7BC)
        static let text = NSColor(rgb: 0x4A3020)
        static let sub = NSColor(rgb: 0x93714F)
        static let accent = NSColor(rgb: 0xF0A04B)
        static let accentDark = NSColor(rgb: 0xC46F2A)
        static let button = NSColor(rgb: 0xFFE2A8)
        static let buttonHover = NSColor(rgb: 0xFFEDC8)
        static let buttonDown = NSColor(rgb: 0xF2C97A)
        static let buttonShade = NSColor(rgb: 0xE5B565)
        static let muted = NSColor(rgb: 0xE4D3B6)
        static let mutedShade = NSColor(rgb: 0xD2BE9C)
        static let heart = NSColor(rgb: 0xFF5C7C)
        /// 每张卡片头像后面的小背景：猫暖橙、狗草绿、蛇沙黄、鱼缸水蓝
        static func backdrop(_ pet: StarterPet) -> NSColor {
            switch pet {
            case .cat: return NSColor(rgb: 0xFBE3C8)
            case .dog: return NSColor(rgb: 0xDDEFCF)
            case .snake: return NSColor(rgb: 0xF3E6B8)
            case .aquarium: return NSColor(rgb: 0xD6ECF7)
            case .tiger: return NSColor(rgb: 0xFCE0C4)
            }
        }
    }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: 排版

    private let cardTop: CGFloat = 92
    private let cardH: CGFloat = 228
    private let gap: CGFloat = 12
    private var cardW: CGFloat { ((bounds.width - pad * 2 - gap * 3) / 4).rounded(.down) }

    private func cardRect(_ pet: StarterPet) -> NSRect {
        let i = CGFloat(Self.order.firstIndex(of: pet) ?? 0)
        return NSRect(x: pad + i * (cardW + gap), y: cardTop, width: cardW, height: cardH)
    }

    private var confirmRect: NSRect {
        let w: CGFloat = 280
        return NSRect(x: ((bounds.width - w) / 2).rounded(), y: cardTop + cardH + 18, width: w, height: 40)
    }

    private func hit(at p: NSPoint) -> Hit? {
        if confirmRect.contains(p) { return .confirm }
        for pet in Self.order where cardRect(pet).contains(p) { return .card(pet) }
        return nil
    }

    // MARK: 画

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.imageInterpolation = .none
        let b = bounds
        fillCut(b, C.outline)
        fillCut(b.insetBy(dx: u, dy: u), C.wood)
        NSRect(x: b.minX + 2 * u, y: b.minY + u, width: b.width - 4 * u, height: u).paint(C.woodLight)
        fillCut(b.insetBy(dx: 3 * u, dy: 3 * u), C.paper)

        centered(L10n.tr("Who moves in first?", "谁先搬进你家？", "誰先搬進你家？"),
                 y: 26, size: 22, weight: .bold, color: C.text)
        centered(L10n.tr("Pick one friend to start with. More can join your home later.",
                         "先选一个小伙伴，以后还能认识更多朋友。",
                         "先選一個小夥伴，以後還能認識更多朋友。"),
                 y: 58, size: 13, weight: .medium, color: C.sub)

        for pet in Self.order { drawCard(pet) }
        drawConfirm()
    }

    private func drawCard(_ pet: StarterPet) {
        let r = cardRect(pet)
        let picked = selected == pet
        let hovering = hover == .card(pet)
        fillCut(r, picked ? C.accentDark : C.outline)
        let fill = picked ? C.cardPicked : (hovering ? C.cardHover : C.card)
        fillCut(r.insetBy(dx: u, dy: u), fill)
        if picked {                                        // 选中的卡片：再多一圈橙色的边
            strokeCut(r.insetBy(dx: u, dy: u), C.accent)
        }
        // 头像
        let box = NSRect(x: r.minX + 9, y: r.minY + 9, width: r.width - 18, height: 104)
        fillCut(box, C.backdrop(pet))
        NSRect(x: box.minX, y: box.maxY - 12, width: box.width, height: 12).paint(C.paperDark)   // 地面
        if let img = portraits[pet] ?? nil {
            let w = CGFloat(img.width), h = CGFloat(img.height)
            let k: CGFloat = max(1, min(4, ((box.width - 16) / w).rounded(.down), ((box.height - 14) / h).rounded(.down)))
            let ir = NSRect(x: (box.midX - w * k / 2).rounded(), y: (box.maxY - 6 - h * k).rounded(), width: w * k, height: h * k)
            NSImage(cgImage: img, size: ir.size).draw(in: ir, from: .zero, operation: .sourceOver, fraction: 1,
                                                     respectFlipped: true, hints: [.interpolation: NSNumber(value: NSImageInterpolation.none.rawValue)])
        }
        if picked { drawHeart(at: NSPoint(x: box.maxX - 20, y: box.minY + 6)) }
        // 名字和介绍
        let textX = r.minX + 10, textW = r.width - 20
        line(pet.displayName, x: textX, y: box.maxY + 8, width: textW, size: 17, weight: .bold, color: C.text)
        let name = roll?.petName(pet) ?? ""
        line(name, x: textX, y: box.maxY + 31, width: textW, size: 12, weight: .bold, color: C.accentDark)
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byWordWrapping
        NSAttributedString(string: pet.blurb, attributes: [.font: InfoPanelView.font(11.5, .medium), .foregroundColor: C.sub, .paragraphStyle: para])
            .draw(with: NSRect(x: textX, y: box.maxY + 51, width: textW, height: r.maxY - box.maxY - 53),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    private func drawConfirm() {
        let r = confirmRect
        let enabled = selected != nil
        let down = enabled && pressed == .confirm && hover == .confirm
        fillCut(r, C.outline)
        let inner = r.insetBy(dx: u, dy: u)
        inner.paint(!enabled ? C.muted : (down ? C.buttonDown : (hover == .confirm ? C.buttonHover : C.button)))
        if !down { NSRect(x: inner.minX, y: inner.maxY - u, width: inner.width, height: u).paint(enabled ? C.buttonShade : C.mutedShade) }
        let title: String
        if let pet = selected {
            let name = roll?.petName(pet) ?? pet.displayName
            title = pet == .aquarium
                ? L10n.tr("Set up the fish tank", "摆好鱼缸", "擺好魚缸")
                : L10n.tr("Bring \(name) home", "带\(name)回家", "帶\(name)回家")
        } else {
            title = L10n.tr("Pick one above", "先在上面选一个", "先在上面選一個")
        }
        let t = NSAttributedString(string: title, attributes: [.font: InfoPanelView.font(15, .bold), .foregroundColor: enabled ? C.text : C.sub])
        let s = t.size()
        t.draw(at: NSPoint(x: r.midX - s.width / 2, y: r.midY - s.height / 2 + (down ? 1 : -1.5)))
    }

    // MARK: 小工具

    private func centered(_ s: String, y: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        let a = NSAttributedString(string: s, attributes: [.font: InfoPanelView.font(size, weight), .foregroundColor: color])
        a.draw(at: NSPoint(x: ((bounds.width - a.size().width) / 2).rounded(), y: y))
    }

    private func line(_ s: String, x: CGFloat, y: CGFloat, width: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        let one = NSMutableParagraphStyle()
        one.lineBreakMode = .byTruncatingTail
        NSAttributedString(string: s, attributes: [.font: InfoPanelView.font(size, weight), .foregroundColor: color, .paragraphStyle: one])
            .draw(with: NSRect(x: x, y: y, width: width, height: size + 8), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    /// 四个角各切掉一格的矩形（像素风的"圆角"）
    private func fillCut(_ r: NSRect, _ color: NSColor) {
        color.setFill()
        NSRect(x: r.minX + u, y: r.minY, width: r.width - 2 * u, height: r.height).fill()
        NSRect(x: r.minX, y: r.minY + u, width: r.width, height: r.height - 2 * u).fill()
    }

    /// 沿着里面画一圈 1 格宽的边
    private func strokeCut(_ r: NSRect, _ color: NSColor) {
        NSRect(x: r.minX + u, y: r.minY, width: r.width - 2 * u, height: u).paint(color)
        NSRect(x: r.minX + u, y: r.maxY - u, width: r.width - 2 * u, height: u).paint(color)
        NSRect(x: r.minX, y: r.minY + u, width: u, height: r.height - 2 * u).paint(color)
        NSRect(x: r.maxX - u, y: r.minY + u, width: u, height: r.height - 2 * u).paint(color)
    }

    /// 选中时右上角一颗小爱心（7×6 格，每格 2pt）
    private func drawHeart(at p: NSPoint) {
        let rows = [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where ch == "#" {
                NSRect(x: p.x + CGFloat(x) * 2, y: p.y + CGFloat(y) * 2, width: 2, height: 2).paint(C.heart)
            }
        }
    }

    // MARK: 鼠标

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseMoved(with event: NSEvent) { setHover(hit(at: convert(event.locationInWindow, from: nil))) }
    override func mouseExited(with event: NSEvent) { setHover(nil) }

    override func mouseDown(with event: NSEvent) {
        pressed = hit(at: convert(event.locationInWindow, from: nil))
        hover = pressed
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        let h = hit(at: convert(event.locationInWindow, from: nil))
        let was = pressed
        pressed = nil
        needsDisplay = true
        guard let h, h == was else { return }
        switch h {
        case .card(let pet):
            selected = pet                              // 只能选一个：选新的，旧的自动取消
        case .confirm:
            if let pet = selected { onConfirm?(pet) }
        }
    }

    override func rightMouseDown(with event: NSEvent) {}

    private func setHover(_ h: Hit?) {
        if h != hover {
            hover = h
            needsDisplay = true
        }
    }

    /// 测试用：直接选中一张卡片
    func select(_ pet: StarterPet) { selected = pet }
}
