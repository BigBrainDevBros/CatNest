#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif

/// 右键猫咪弹出的信息面板，像游戏里的"角色卡"。
/// 点面板外面任何地方就会关掉；开着的时候每秒刷新一次（陪伴时长会走）。
@MainActor
final class InfoPanelController: NSObject {
    var infoProvider: (@MainActor () -> MenuInfo)?
    var portraitProvider: (@MainActor () -> CGImage?)?
    var onFeed: (@MainActor () -> Void)?
    var onWater: (@MainActor () -> Void)?
    var onToggleCabinet: (@MainActor () -> Void)?
    var onAdopt: (@MainActor () -> Void)?
    var onRename: (@MainActor () -> Void)?
    var onScale: (@MainActor (Int) -> Void)?        // -1 = 小一档，+1 = 大一档
    var onToggleHidden: (@MainActor () -> Void)?
    var onQuit: (@MainActor () -> Void)?
    var onShop: (@MainActor (CGRect) -> Void)?     // 打开小鱼干商店（传入猫的位置，商店弹在猫上方）
    var onRedeem: (@MainActor () -> Void)?
    var onSwitchCat: (@MainActor (Int) -> Void)?
    var onGiveAway: (@MainActor () -> Void)?        // 送给新家（见 AppGiveaway.swift）
    var onErrand: (@MainActor (PetErrand) -> Void)?     // 去玩 / 回家 / 游乐屋（见 AppErrands.swift）
    var onTakeBack: (@MainActor () -> Void)?        // 把回来做客的猫接回家

    private let panel: PetPanel
    private let view: InfoPanelView
    private var timer: Timer?
    private var monitors: [Any] = []
    private var lastAnchor: CGRect = .zero          // 上次弹出时猫在哪

    override init() {
        view = InfoPanelView(frame: NSRect(origin: .zero, size: InfoPanelView.size))
        panel = PetPanel(size: InfoPanelView.size, level: PetPanel.Layer.menu)
        super.init()
        panel.contentView = view
        panel.ignoresMouseEvents = false         // 面板整块都接收点击
        panel.hasShadow = true                   // 透明窗口的阴影会贴着画出来的形状，像浮在桌面上
        view.onButton = { [unowned self] button in self.handle(button) }
    }

    var isVisible: Bool { panel.isVisible }

    /// 在 anchor（屏幕坐标里猫 / 玩具的位置）上方弹出；上面放不下就放下面
    func show(near anchor: CGRect) {
        lastAnchor = anchor
        refresh()
        let size = InfoPanelView.size
        let vf = (NSScreen.screens.first { $0.frame.contains(CGPoint(x: anchor.midX, y: anchor.midY)) }
                  ?? NSScreen.screens.first)?.visibleFrame ?? .zero
        var y = anchor.maxY + 10
        if y + size.height > vf.maxY { y = anchor.minY - size.height - 10 }
        let x = clamp(anchor.midX - size.width / 2, vf.minX + 8, vf.maxX - size.width - 8)
        y = clamp(y, vf.minY + 8, vf.maxY - size.height - 8)
        panel.setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))
        if !panel.isVisible {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in       // 0.12 秒淡入
                ctx.duration = 0.12
                panel.animator().alphaValue = 1
            }
        }
        startWatching()
    }

    func close() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        timer?.invalidate()
        timer = nil
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
    }

    func refreshIfVisible() {
        if isVisible { refresh() }
    }

    deinit {
        timer?.invalidate()
        monitors.forEach(NSEvent.removeMonitor)
    }

    private func refresh() {
        view.info = infoProvider?()
        view.portrait = portraitProvider?()
    }

    private func tick() { refresh() }

    private func startWatching() {
        if timer == nil {
            timer = makeTimer(1, tolerance: 0.2) { [unowned self] in self.tick() }
        }
        guard monitors.isEmpty else { return }
        // 点到别的 App 上（global monitor，监听鼠标不需要额外权限）
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }) { monitors.append(m) }
        // 点到我们自己的其他窗口上（猫、玩具、柜子）
        if let m = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] event in
            MainActor.assumeIsolated {
                if event.window !== self?.panel { self?.close() }
            }
            return event
        }) { monitors.append(m) }
        // Esc 键关闭
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            if event.keyCode == 53 {
                MainActor.assumeIsolated { self?.close() }
                return nil
            }
            return event
        }) { monitors.append(m) }
    }

    /// 关掉面板，看着它走过去
    private func errand(_ e: PetErrand) {
        guard view.info?.errands.contains(e) == true else { return }
        close()
        onErrand?(e)
    }

    private func handle(_ button: InfoPanelView.Button) {
        switch button {
        case .water:
            onWater?()
            refresh()
        case .feed:
            onFeed?()
            refresh()
        case .cabinet:
            onToggleCabinet?()
            refresh()
        case .rename:
            close()                                  // 先关面板，再弹输入框
            onRename?()
        case .adopt:
            if view.info?.canAdopt == true {
                if view.info?.isVisitor == true { onTakeBack?() } else { onAdopt?() }
            }
            refresh()
        case .giveAway:
            guard view.info?.canGiveAway == true else { return }
            close()                                  // 先关面板，再弹确认框
            onGiveAway?()
        case .scaleDown:
            onScale?(-1)
        case .scaleUp:
            onScale?(1)
        case .hide:
            close()
            onToggleHidden?()
        case .quit:
            onQuit?()
        case .shop:
            close()                                  // 先关面板，再开商店
            onShop?(lastAnchor)
        case .redeem:
            close()
            onRedeem?()
        case .prevCat:
            onSwitchCat?(-1)
            refresh()
        case .nextCat:
            onSwitchCat?(1)
            refresh()
        case .play: errand(.play)
        case .goHome: errand(.home)
        case .playhouse: errand(.playhouse)
        case .hideOne: errand(.hide)
        case .close:
            close()
        }
    }
}

// MARK: - 面板的样子

/// 面板本身：全部用代码画（像素风的木框、纸张、按钮），按钮的点击也自己判断。
/// isFlipped = true：坐标原点在左上角、y 向下，排版文字更直观。
final class InfoPanelView: NSView {
    #if canImport(AppKit) && !WINSHIM      // 读屏用的说明，Windows 版没有
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .popover }
    override func accessibilityLabel() -> String? { info?.title ?? "CatNest Info Panel" }
    #endif
    enum Button: CaseIterable { case feed, water, cabinet, adopt, shop, redeem, hide, quit, rename, scaleDown, scaleUp, prevCat, nextCat, giveAway, play, goHome, playhouse, hideOne, close }

    static let size = NSSize(width: 288, height: 543 + ErrandRow.extra)
    var info: MenuInfo? { didSet { needsDisplay = true } }
    var portrait: CGImage? { didSet { needsDisplay = true } }
    var onButton: ((Button) -> Void)?

    private let u: CGFloat = 3              // 一个像素格 = 3pt，和猫一样
    private let pad: CGFloat = 18
    private var hover: Button?
    private var pressed: Button?
    private var renameRect = NSRect.zero         // 名字旁边的"改名"小按钮（不能改名时是空的）

    /// 配色：暖色木头 + 奶油色纸张
    private enum C {
        static let outline = NSColor(rgb: 0x2B2228)
        static let wood = NSColor(rgb: 0xB07A4F)
        static let woodLight = NSColor(rgb: 0xD29A68)
        static let paper = NSColor(rgb: 0xFFF4DF)
        static let paperDark = NSColor(rgb: 0xF1DDB9)
        static let text = NSColor(rgb: 0x4A3020)
        static let sub = NSColor(rgb: 0x93714F)
        static let accent = NSColor(rgb: 0xF0A04B)
        static let accentDark = NSColor(rgb: 0xC46F2A)
        static let button = NSColor(rgb: 0xFFE2A8)
        static let buttonHover = NSColor(rgb: 0xFFEDC8)
        static let buttonDown = NSColor(rgb: 0xF2C97A)
        static let buttonShade = NSColor(rgb: 0xE5B565)
        static let quit = NSColor(rgb: 0xF8CFC4)
        static let quitShade = NSColor(rgb: 0xE5A898)
        static let muted = NSColor(rgb: 0xE4D3B6)
        static let mutedShade = NSColor(rgb: 0xD2BE9C)
        static let soft = NSColor(rgb: 0xFBE1D3)        // "送给新家"：淡淡的粉色，不抢眼
        static let softShade = NSColor(rgb: 0xEDC2AD)
    }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: 排版（每个按钮在哪）

    private var buttonWidth: CGFloat { (bounds.width - pad * 2 - 8) / 2 }

    private var errandRow: ErrandRow { ErrandRow(x: pad, y: 291, width: bounds.width - pad * 2) }

    private func rect(for button: Button) -> NSRect {
        let w = buttonWidth, h: CGFloat = 34
        let top: CGFloat = 291 + ErrandRow.extra
        switch button {
        case .feed: return NSRect(x: pad, y: top, width: w, height: h)
        case .water: return NSRect(x: pad + w + 8, y: top, width: w, height: h)
        case .cabinet: return NSRect(x: pad, y: top + h + 8, width: w, height: h)
        case .adopt: return NSRect(x: pad + w + 8, y: top + h + 8, width: w, height: h)
        case .shop: return NSRect(x: pad, y: top + (h + 8) * 2, width: w, height: h)
        case .redeem: return NSRect(x: pad + w + 8, y: top + (h + 8) * 2, width: w, height: h)
        case .hide: return NSRect(x: pad, y: top + (h + 8) * 3, width: w, height: h)
        case .quit: return NSRect(x: pad + w + 8, y: top + (h + 8) * 3, width: w, height: h)
        case .rename: return renameRect
        case .scaleDown: return NSRect(x: bounds.width - pad - 126, y: top + (h + 8) * 4, width: 30, height: 26)
        case .scaleUp: return NSRect(x: bounds.width - pad - 30, y: top + (h + 8) * 4, width: 30, height: 26)
        case .giveAway: return NSRect(x: pad, y: top + (h + 8) * 4 + 40, width: bounds.width - pad * 2, height: 26)   // 最下面单独一行
        case .play: return errandRow.rect(.play)
        case .goHome: return errandRow.rect(.home)
        case .playhouse: return errandRow.rect(.playhouse)
        case .hideOne: return errandRow.rect(.hide)
        case .prevCat: return (info?.catCount ?? 1) > 1 ? NSRect(x: pad + 3, y: pad + 72 - 21, width: 18, height: 18) : .zero
        case .nextCat: return (info?.catCount ?? 1) > 1 ? NSRect(x: pad + 72 - 21, y: pad + 72 - 21, width: 18, height: 18) : .zero
        case .close: return NSRect(x: bounds.width - 33, y: 12, width: 21, height: 21)
        }
    }

    private func button(at p: NSPoint) -> Button? {
        Button.allCases.first { rect(for: $0).contains(p) }
    }

    private func title(for button: Button) -> String {
        switch button {
        case .feed:
            let pct = Int(((info?.foodLevel ?? 0) * 100).rounded())
            return L10n.tr("🍖 Food \(pct)%", "🍖 加猫粮 \(pct)%", "🍖 加貓糧 \(pct)%")
        case .water:
            let pct = Int(((info?.waterLevel ?? 0) * 100).rounded())
            return L10n.tr("💧 Water \(pct)%", "💧 加水 \(pct)%", "💧 加水 \(pct)%")
        case .cabinet: return (info?.cabinetOpen ?? false)
            ? L10n.tr("🧸 Close Toy Box", "🧸 关上玩具柜", "🧸 關上玩具櫃")
            : L10n.tr("🧸 Open Toy Box", "🧸 打开玩具柜", "🧸 打開玩具櫃")
        case .adopt where info?.isVisitor == true: return (info?.canAdopt ?? false)
            ? L10n.tr("🏠 Take It Back", "🏠 接回家", "🏠 接回家")
            : L10n.tr("🏠 Home Full", "🏠 家里满啦", "🏠 家裡滿啦")
        case .adopt where info?.isStray == true: return (info?.canAdopt ?? false)
            ? L10n.tr("🐾 Take It In", "🐾 收养它", "🐾 收養牠")
            : L10n.tr("🐾 House Full", "🐾 家里满啦", "🐾 家裡滿啦")
        case .adopt: return (info?.canAdopt ?? false)
            ? L10n.tr("🐾 Adopt Cat", "🐾 领养新猫", "🐾 領養新貓")
            : L10n.tr("🐾 Max 2 Cats", "🐾 已有两只啦", "🐾 已有兩隻啦")
        case .rename: return L10n.tr("Rename", "改名", "改名")
        case .scaleDown: return "−"
        case .scaleUp: return "+"
        case .prevCat: return "‹"
        case .nextCat: return "›"
        case .shop: return L10n.tr("🛒 Fish Shop", "🛒 小鱼干商店", "🛒 小魚乾商店")
        case .redeem: return L10n.tr("🎁 Redeem", "🎁 兑换码", "🎁 兌換碼")
        case .hide: return L10n.tr("🙈 Hide All", "🙈 全部隐藏", "🙈 全部隱藏")
        case .quit: return L10n.tr("👋 Quit", "👋 退出", "👋 退出")
        case .giveAway: return info?.giveAwayTitle ?? ""
        case .play, .goHome, .playhouse, .hideOne, .close: return ""      // 那一排按钮自己画字（见 ErrandRow.swift）
        }
    }

    // MARK: 画

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.imageInterpolation = .none
        let b = bounds

        // 外框：深色描边 → 木头边框 → 奶油色纸张（四个角都切掉一格，像素风的"圆角"）
        fillCut(b, C.outline)
        fillCut(b.insetBy(dx: u, dy: u), C.wood)
        NSRect(x: b.minX + 2 * u, y: b.minY + u, width: b.width - 4 * u, height: u).paint(C.woodLight)   // 木框上沿的高光
        fillCut(b.insetBy(dx: 3 * u, dy: 3 * u), C.paper)

        guard let info else { return }

        // 头像框 + 猫
        let portraitBox = NSRect(x: pad, y: pad, width: 72, height: 72)
        fillCut(portraitBox, C.outline)
        fillCut(portraitBox.insetBy(dx: u, dy: u), C.paperDark)
        if let img = portrait {
            let w = CGFloat(img.width), h = CGFloat(img.height)
            let k: CGFloat = (w * 3 <= 60 && h * 3 <= 60) ? 3 : 2         // 尽量用 3pt 一格，太大就用 2pt
            let r = NSRect(x: portraitBox.midX - w * k / 2, y: portraitBox.maxY - 6 - h * k, width: w * k, height: h * k)
            NSImage(cgImage: img, size: r.size).draw(in: r, from: .zero, operation: .sourceOver, fraction: 1,
                                                    respectFlipped: true, hints: [.interpolation: NSNumber(value: NSImageInterpolation.none.rawValue)])
        }

        // 名字、成长阶段小标签、毛色
        let left = portraitBox.maxX + 12
        let renameTitle = NSAttributedString(string: title(for: .rename), attributes: [.font: Self.font(13, .bold)])
        let renameWidth = max(46, renameTitle.size().width + 16)
        let closeLeft = bounds.width - 33
        let maxNameWidth = info.canRename ? max(40, closeLeft - renameWidth - 10 - left) : max(40, closeLeft - 6 - left)
        let nameText = NSAttributedString(string: info.sexSymbol.isEmpty ? info.name : info.name + " " + info.sexSymbol,
                                          attributes: [.font: Self.font(20, .bold), .foregroundColor: C.text])
        let drawnNameWidth = min(nameText.size().width, maxNameWidth)
        nameText.draw(with: NSRect(x: left, y: pad + 2, width: maxNameWidth, height: 26),
                      options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        // 成年前还没改过名：名字右边有个"改名"小按钮
        renameRect = info.canRename ? NSRect(x: min(left + drawnNameWidth + 8, closeLeft - renameWidth - 4), y: pad + 3, width: renameWidth, height: 24) : .zero
        if info.canRename { drawButton(.rename) }
        let chipText = NSAttributedString(string: info.stageName, attributes: [.font: Self.font(12, .bold), .foregroundColor: NSColor.white])
        let chip = NSRect(x: left, y: pad + 32, width: chipText.size().width + 16, height: 20)
        fillCut(chip, C.accentDark)
        fillCut(chip.insetBy(dx: u, dy: u), C.accent)
        chipText.draw(at: NSPoint(x: chip.minX + 8, y: chip.minY + (chip.height - chipText.size().height) / 2))
        let coatPara = NSMutableParagraphStyle()
        coatPara.lineBreakMode = .byTruncatingTail
        NSAttributedString(string: info.coatSummary, attributes: [.font: Self.font(12, .medium), .foregroundColor: C.sub, .paragraphStyle: coatPara])
            .draw(with: NSRect(x: left, y: pad + 57, width: max(40, b.width - pad - left), height: 18),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        if info.isHousehold {
            drawHousehold(info)                 // 没有猫：不画爱心、成长条和猫的四个状态
            drawButtons(info)
            return
        }
        // 亲密度：5 颗像素爱心，几级就亮几颗（夹紧右边界，避免长标签挤出面板）
        let heartsX = min(chip.maxX + 10, b.width - pad - 5 * 18 + 4)
        for i in 0..<5 {
            drawHeart(at: NSPoint(x: heartsX + CGFloat(i) * 18, y: chip.minY + 3), filled: i < info.bondLevel)
        }

        // 陪伴时长 + 成长进度条
        let row1: CGFloat = 104
        draw(L10n.tr("Companion Time", "陪伴时长", "陪伴時長"), at: NSPoint(x: pad, y: row1), font: Self.font(13, .medium), color: C.sub)
        drawRight(info.companionText, rightX: b.width - pad, y: row1 - 1, font: Self.font(14, .bold), color: C.text)
        let bar = NSRect(x: pad, y: row1 + 22, width: b.width - pad * 2, height: 15)
        fillCut(bar, C.outline)
        let track = bar.insetBy(dx: u, dy: u)
        track.paint(C.paperDark)
        let progress = CGFloat(min(max(info.growthProgress, 0), 1))
        if progress > 0 {
            let filled = NSRect(x: track.minX, y: track.minY, width: max(u, (track.width * progress / u).rounded() * u), height: track.height)
            filled.paint(C.accent)
            NSRect(x: filled.minX, y: filled.maxY - u, width: filled.width, height: u).paint(C.accentDark)
        }
        draw(info.growthLine, at: NSPoint(x: pad, y: bar.maxY + 6), font: Self.font(12, .medium), color: C.sub)

        // 喂食记录
        let row2: CGFloat = 172
        draw(info.fedLine, at: NSPoint(x: pad, y: row2), font: Self.font(13, .medium), color: C.text)
        // 右边：小鱼干有多少，下一个玩具要多少
        let fishText = "🐟 \(info.fish)" + (info.nextToyPrice.map { L10n.tr(" · next toy \($0)", " · 下个玩具 \($0)", " · 下個玩具 \($0)") } ?? "")
        drawRight(fishText, rightX: b.width - pad, y: row2, font: Self.font(12, .bold), color: C.accentDark)

        // 四个状态条：饱食、水分、精力、心情
        let stats: [(String, Double, NSColor)] = [
            (L10n.tr("Full", "饱食", "飽食"), info.fullness, C.accent),
            (L10n.tr("Water", "水分", "水分"), info.hydration, NSColor(rgb: 0x5BAEEA)),
            (L10n.tr("Energy", "精力", "精力"), info.energy, NSColor(rgb: 0x7CC576)),
            (L10n.tr("Mood", "心情", "心情"), info.mood, NSColor(rgb: 0xF58DA6))
        ]
        let colW = (b.width - pad * 2 - 24) / 4
        for (i, stat) in stats.enumerated() {
            let x = pad + CGFloat(i) * (colW + 8)
            draw(stat.0, at: NSPoint(x: x, y: 200), font: Self.font(11, .medium), color: C.sub)
            drawRight("\(Int((stat.1 * 100).rounded()))%", rightX: x + colW, y: 200, font: Self.font(11, .bold), color: C.text)
            let sb = NSRect(x: x, y: 217, width: colW.rounded(), height: 12)
            fillCut(sb, C.outline)
            let inner = sb.insetBy(dx: u, dy: u)
            inner.paint(C.paperDark)
            let w = (inner.width * CGFloat(min(max(stat.1, 0), 1)) / u).rounded() * u
            if w > 0 { NSRect(x: inner.minX, y: inner.minY, width: w, height: inner.height).paint(stat.2) }
        }
        let linePara = NSMutableParagraphStyle()
        linePara.lineBreakMode = .byTruncatingTail
        NSAttributedString(string: info.bondLine, attributes: [.font: Self.font(11, .medium), .foregroundColor: C.sub, .paragraphStyle: linePara])
            .draw(with: NSRect(x: pad, y: 240, width: b.width - pad * 2, height: 16),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        NSAttributedString(string: info.traitLine, attributes: [.font: Self.font(12, .bold), .foregroundColor: C.text, .paragraphStyle: linePara])
            .draw(with: NSRect(x: pad, y: 260, width: b.width - pad * 2, height: 18),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])

        drawButtons(info)
    }

    /// 一只猫都没有时，面板中间这一块：陪伴时长、一段温柔的话、家里有几只宠物
    private func drawHousehold(_ info: MenuInfo) {
        let b = bounds
        let row1: CGFloat = 104
        draw(L10n.tr("Companion Time", "陪伴时长", "陪伴時長"), at: NSPoint(x: pad, y: row1), font: Self.font(13, .medium), color: C.sub)
        drawRight(info.companionText, rightX: b.width - pad, y: row1 - 1, font: Self.font(14, .bold), color: C.text)
        draw(info.growthLine, at: NSPoint(x: pad, y: row1 + 24), font: Self.font(12, .medium), color: C.accentDark)
        let row2: CGFloat = 150
        if !info.fedLine.isEmpty {
            draw(info.fedLine, at: NSPoint(x: pad, y: row2), font: Self.font(13, .medium), color: C.text)
        }
        let fishText = "🐟 \(info.fish)" + (info.nextToyPrice.map { L10n.tr(" · next toy \($0)", " · 下个玩具 \($0)", " · 下個玩具 \($0)") } ?? "")
        drawRight(fishText, rightX: b.width - pad, y: row2, font: Self.font(12, .bold), color: C.accentDark)
        // 一段说明，放在浅色的小纸条里
        let note = NSRect(x: pad, y: 176, width: b.width - pad * 2, height: 78)
        fillCut(note, C.paperDark)
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byWordWrapping
        NSAttributedString(string: info.householdNote, attributes: [.font: Self.font(11.5, .medium), .foregroundColor: C.text, .paragraphStyle: para])
            .draw(with: note.insetBy(dx: 9, dy: 7), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        let linePara = NSMutableParagraphStyle()
        linePara.lineBreakMode = .byTruncatingTail
        NSAttributedString(string: info.traitLine, attributes: [.font: Self.font(12, .bold), .foregroundColor: C.text, .paragraphStyle: linePara])
            .draw(with: NSRect(x: pad, y: 262, width: b.width - pad * 2, height: 18),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    /// 下面那些按钮、大小、"送给新家"
    private func drawButtons(_ info: MenuInfo) {
        let b = bounds
        let errandDown: PetErrand? = switch pressed {
        case .play: .play
        case .goHome: .home
        case .playhouse: .playhouse
        case .hideOne: .hide
        default: nil
        }
        errandRow.draw(enabled: info.errands, pressed: errandDown)
        for button in [Button.feed, .water, .cabinet, .adopt, .shop, .redeem, .hide, .quit, .scaleDown, .scaleUp] { drawButton(button) }
        if info.catCount > 1 {
            drawButton(.prevCat)
            drawButton(.nextCat)
        }
        // 大小：− 100% +（换一档后 App 会自动重启一下）
        let down = rect(for: .scaleDown), up = rect(for: .scaleUp)
        draw(L10n.tr("Overall Size", "所有东西的大小", "所有東西的大小"), at: NSPoint(x: pad, y: down.minY + 5), font: Self.font(12, .medium), color: C.sub)
        let pct = NSAttributedString(string: "\(info.sizePercent)%", attributes: [.font: Self.font(13, .bold), .foregroundColor: C.text])
        pct.draw(at: NSPoint(x: (down.maxX + up.minX) / 2 - pct.size().width / 2, y: down.midY - pct.size().height / 2))
        // 最下面：一条虚线隔开，再放"送给新家"（不常用，所以放在最底下、颜色也淡一点）
        let sepY = rect(for: .giveAway).minY - 8
        var dx = pad
        while dx < b.width - pad {
            NSRect(x: dx, y: sepY, width: u, height: u).paint(C.paperDark)
            dx += u * 2
        }
        drawButton(.giveAway)
        drawCloseButton()
    }

    private func drawButton(_ button: Button) {
        let r = rect(for: button)
        let isQuit = button == .quit
        let isSoft = button == .giveAway
        let disabled = (button == .adopt && info?.canAdopt == false) || (isSoft && info?.canGiveAway != true)
        let down = !disabled && pressed == button && hover == button
        let idle = isQuit ? C.quit : (isSoft ? C.soft : C.button)
        let fill = disabled ? C.muted : (down ? C.buttonDown : (hover == button ? C.buttonHover : idle))
        fillCut(r, C.outline)
        let inner = r.insetBy(dx: u, dy: u)
        inner.paint(fill)
        if !down {                                  // 底下一条深色，像按钮的厚度；按下去时消失
            NSRect(x: inner.minX, y: inner.maxY - u, width: inner.width, height: u)
                .paint(shade(for: button, disabled: disabled))
        }
        let fontSize: CGFloat = isSoft ? 12 : 13
        let text = NSAttributedString(string: title(for: button),
                                      attributes: [.font: Self.font(fontSize, .bold), .foregroundColor: disabled ? C.sub : C.text])
        let s = text.size()
        text.draw(at: NSPoint(x: r.midX - s.width / 2, y: r.midY - s.height / 2 - (down ? 0 : 1.5) + (down ? 1 : 0)))
    }

    /// 按钮底下那条"厚度"的颜色
    private func shade(for button: Button, disabled: Bool) -> NSColor {
        if disabled { return C.mutedShade }
        if hover == button { return C.buttonShade }
        if button == .quit { return C.quitShade }
        if button == .giveAway { return C.softShade }
        return C.buttonShade
    }

    /// 一颗 7×6 格的像素爱心（每格 2pt）
    private func drawHeart(at p: NSPoint, filled: Bool) {
        let rows = [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
        let color = filled ? NSColor(rgb: 0xFF5C7C) : NSColor(rgb: 0xE0C9A0)
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where ch == "#" {
                NSRect(x: p.x + CGFloat(x) * 2, y: p.y + CGFloat(y) * 2, width: 2, height: 2).paint(color)
            }
        }
    }

    /// 右上角的像素 ×
    private func drawCloseButton() {
        let r = rect(for: .close)
        let color = hover == .close ? C.accentDark : C.sub
        for i in 1...5 {
            NSRect(x: r.minX + CGFloat(i) * u, y: r.minY + CGFloat(i) * u, width: u, height: u).paint(color)
            NSRect(x: r.minX + CGFloat(6 - i) * u, y: r.minY + CGFloat(i) * u, width: u, height: u).paint(color)
        }
    }

    // MARK: 小工具

    /// 填一个四个角各切掉一格的矩形
    private func fillCut(_ r: NSRect, _ color: NSColor) {
        color.setFill()
        NSRect(x: r.minX + u, y: r.minY, width: r.width - 2 * u, height: r.height).fill()
        NSRect(x: r.minX, y: r.minY + u, width: r.width, height: r.height - 2 * u).fill()
    }

    private func draw(_ s: String, at p: NSPoint, font: NSFont, color: NSColor) {
        NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color]).draw(at: p)
    }

    private func drawRight(_ s: String, rightX: CGFloat, y: CGFloat, font: NSFont, color: NSColor) {
        let a = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color])
        a.draw(at: NSPoint(x: rightX - a.size().width, y: y))
    }

    /// 圆体字（系统字体的 rounded 版本），看起来更可爱
    static func font(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        guard let d = base.fontDescriptor.withDesign(.rounded) else { return base }
        return NSFont(descriptor: d, size: size) ?? base
    }

    // MARK: 鼠标（按钮按下 / 抬起 / 悬停）

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        // .activeAlways：我们的 App 不在前台也能收到鼠标移动
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseMoved(with event: NSEvent) { setHover(button(at: convert(event.locationInWindow, from: nil))) }
    override func mouseExited(with event: NSEvent) { setHover(nil) }
    override func mouseDragged(with event: NSEvent) { setHover(button(at: convert(event.locationInWindow, from: nil))) }

    override func mouseDown(with event: NSEvent) {
        pressed = button(at: convert(event.locationInWindow, from: nil))
        hover = pressed
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        let b = button(at: convert(event.locationInWindow, from: nil))
        let wasPressed = pressed
        pressed = nil
        needsDisplay = true
        if let b, b == wasPressed { onButton?(b) }
    }

    override func rightMouseDown(with event: NSEvent) {}      // 在面板上右键什么都不做

    private func setHover(_ b: Button?) {
        if b != hover {
            hover = b
            needsDisplay = true
        }
    }
}

extension NSColor {
    /// NSColor(rgb: 0xF0A04B)
    convenience init(rgb: UInt32) {
        self.init(srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
                  blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}

extension NSRect {
    /// 用某个颜色填满这个矩形
    func paint(_ color: NSColor) {
        color.setFill()
        fill()
    }
}
