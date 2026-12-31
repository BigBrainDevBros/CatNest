#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 商店里的一件商品
struct ShopItem {
    enum ID: String, CaseIterable {
        // 顺序就是"全部"里从上到下的顺序：和分类标签一样一组一组排，先是宠物，后面跟着它的家
        // 猫（改名卡只有猫用得上，见 AppRenameCard.swift）
        case feeder, tank, treat, tree, catHouse, renameCard
        // 狗
        case dog, dogHouse, dogBed
        // 小动物；branch 是垂下来的树枝，给小鸟停的，一张卡片管三根
        case snake, terrarium, bird, birdPerch, branch, hamster, hamsterCage, tiger, tigerDen
        // 鱼缸和水生动物（见 AppAquarium.swift）
        case aquarium, aquaGoldfish, aquaClownfish, aquaJellyfish, aquaAxolotl, aquaTurtle, aquaOrca
        // 玩具；playhouse 是游乐屋（见 AppHomes.swift）
        case toy, catnip, playhouse
        // 全屏小屋的装饰（见 AppDecor.swift）
        case fireplace, bookshelf, gallery, christmasTree, stringLights

        /// 是哪种小家 / 哪种装饰（别的商品 = nil；名字和 PetHomeKind、RoomDecor 里的一样）
        var home: PetHomeKind? { PetHomeKind(rawValue: rawValue) }
        var decor: RoomDecor? { RoomDecor(rawValue: rawValue) }
        /// 放在哪个分类标签下。故意不写 default：加了新商品没分类，编译就会报错
        var category: Category {
            switch self {
            case .feeder, .tank, .treat, .tree, .catHouse, .renameCard:
                return .cats
            case .dog, .dogHouse, .dogBed:
                return .dogs
            case .snake, .terrarium, .bird, .birdPerch, .branch, .hamster, .hamsterCage, .tiger, .tigerDen:
                return .smallPets
            case .aquarium, .aquaGoldfish, .aquaClownfish, .aquaJellyfish, .aquaAxolotl, .aquaTurtle, .aquaOrca:
                return .fishTank
            case .toy, .catnip, .playhouse:
                return .toys
            case .fireplace, .bookshelf, .gallery, .christmasTree, .stringLights:
                return .room
            }
        }
        /// 买了以后变样的是桌面上的哪件东西
        var thing: DeskThing? {
            if let home { return .home(home) }
            switch self {
            case .feeder: return .bowl
            case .tank: return .fountain
            case .tree: return .tree
            case .treat: return .treats
            case .dogHouse: return .dogHouse
            case .aquarium, .aquaGoldfish, .aquaClownfish, .aquaJellyfish, .aquaAxolotl, .aquaTurtle, .aquaOrca: return .aquarium
            default: return nil
            }
        }
    }
    var id: ID
    var icon: CGImage?        // 像素小图标（已裁好边，1 像素 = 1 格），画的时候用最近邻放大
    var name: String          // "自动喂食器"
    var detail: String        // 一两行说明，比如 "Lv 2 → 3：能存 12 碗猫粮"（可能含 \n）
    var levelText: String?    // 右上角小标签，比如 "Lv 2/5"、"3/7"；nil 不画
    var price: Int?           // nil = 满级 / 现在买不了
    var buttonTitle: String   // "买" / "升级" / "已满级" / "架子是满的"
    var available: Bool       // false：已满级或现在不能买（按钮灰掉，不显示价格）
    var hidden = false        // true：现在先不摆出来（比如还没有鱼缸时，水生动物的卡片）

    enum Category: Int, CaseIterable {
        case all, cats, dogs, smallPets, fishTank, toys, room
        /// 标签上的字：英文、简体、繁体
        var names: (en: String, hans: String, hant: String) {
            switch self {
            case .all: return ("All", "全部", "全部")
            case .cats: return ("Cats", "猫", "貓")
            case .dogs: return ("Dogs", "狗", "狗")
            case .smallPets: return ("Small Pets", "小动物", "小動物")
            case .fishTank: return ("Fish Tank", "鱼缸", "魚缸")
            case .toys: return ("Toys", "玩具", "玩具")
            case .room: return ("Room", "小屋", "小屋")
            }
        }
        var title: String { L10n.tr(names.en, names.hans, names.hant) }
    }
}

/// 商店面板要显示的全部信息
struct ShopInfo {
    var fish: Int             // 现在有多少小鱼干
    var items: [ShopItem]     // 按顺序摆成两列，一页 8 个，多了就翻页
}

/// 小鱼干商店的弹出面板，样子和右键信息面板一样（木框 + 纸张）。
/// 点面板外面就关掉；开着的时候每秒刷新一次（小鱼干数量会变）。
@MainActor
final class ShopPanelController: NSObject {
    var infoProvider: (@MainActor () -> ShopInfo)?
    var onBuy: (@MainActor (ShopItem.ID) -> Void)?   // 点了某件商品的购买按钮（只在买得起时调用）
    var onRedeem: (@MainActor () -> Void)?

    private let panel: PetPanel
    private let view: ShopPanelView
    private var timer: Timer?
    private var monitors: [Any] = []

    override init() {
        view = ShopPanelView(frame: NSRect(origin: .zero, size: ShopPanelView.size))
        panel = PetPanel(size: ShopPanelView.size, level: PetPanel.Layer.menu)
        super.init()
        panel.contentView = view
        panel.ignoresMouseEvents = false         // 面板整块都接收点击
        panel.hasShadow = true                   // 阴影贴着画出来的形状
        view.onBuy = { [unowned self] id in self.buy(id) }
        view.onRedeem = { [unowned self] in
            self.close()
            self.onRedeem?()
        }
        view.onClose = { [unowned self] in self.close() }
    }

    var isVisible: Bool { panel.isVisible }

    /// anchor 是屏幕坐标：放在它上方，放不下就放下面；nil 就放在主屏幕正中间
    func show(near anchor: CGRect?) {
        refresh()
        let size = ShopPanelView.size
        var origin: NSPoint
        if let anchor {
            let vf = (NSScreen.screens.first { $0.frame.contains(CGPoint(x: anchor.midX, y: anchor.midY)) }
                      ?? NSScreen.screens.first)?.visibleFrame ?? .zero
            var y = anchor.maxY + 10
            if y + size.height > vf.maxY { y = anchor.minY - size.height - 10 }
            let x = clamp(anchor.midX - size.width / 2, vf.minX + 8, vf.maxX - size.width - 8)
            y = clamp(y, vf.minY + 8, vf.maxY - size.height - 8)
            origin = NSPoint(x: x, y: y)
        } else {
            let vf = NSScreen.screens.first?.visibleFrame ?? .zero    // 第一块屏幕 = 有菜单栏和 Dock 的那块
            origin = NSPoint(x: vf.midX - size.width / 2, y: vf.midY - size.height / 2)
        }
        panel.setFrameOrigin(NSPoint(x: origin.x.rounded(), y: origin.y.rounded()))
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

    private func refresh() { view.info = infoProvider?() }

    private func tick() { refresh() }

    /// 买东西：先交给外面处理，再刷新，最后让那张卡片闪一下
    private func buy(_ id: ShopItem.ID) {
        onBuy?(id)
        refresh()
        view.flash(id)
    }

    private func startWatching() {
        if timer == nil {
            timer = makeTimer(1, tolerance: 0.2) { [unowned self] in self.tick() }
        }
        guard monitors.isEmpty else { return }
        // 点到别的 App 上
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
}

// MARK: - 面板的样子

/// 商店面板：标题 + 小鱼干数量，下面两列商品卡片（一页 4 行 8 个），最下面是翻页的 ‹ 1/2 ›。全部用代码画。
/// isFlipped = true：原点在左上角、y 向下。
final class ShopPanelView: NSView {
    #if canImport(AppKit) && !WINSHIM      // 读屏用的说明，Windows 版没有
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .popover }
    override func accessibilityLabel() -> String? {
        L10n.tr("CatNest Fish Shop", "CatNest 小鱼干商店", "CatNest 小魚乾商店")
    }
    #endif
    /// 鼠标能点的东西：分类标签、第几件商品的按钮、兑换码按钮、翻页、右上角的 ×
    enum Target: Equatable { case tab(ShopItem.Category), buy(Int), redeem, close, prevPage, nextPage }

    static let size = NSSize(width: 520, height: 600)
    static let perPage = 8
    private var lastSignature = ""
    private(set) var activeCategory: ShopItem.Category = .all
    var info: ShopInfo? {
        didSet {
            let sig = Self.signature(of: info, category: activeCategory)
            rebuildShown()
            if sig != lastSignature {
                lastSignature = sig
                needsDisplay = true
            }
        }
    }
    /// 现在摆出来的商品（藏起来的和未选分类的不算）
    private(set) var shown: [ShopItem] = []
    /// 现在看的是第几页（从 0 开始）
    private(set) var page = 0
    var pageCount: Int { max(1, (shown.count + Self.perPage - 1) / Self.perPage) }
    /// 这一页上的商品：(在 shown 里是第几个, 商品)
    private var pageItems: [(index: Int, item: ShopItem)] {
        let start = page * Self.perPage
        let end = min(shown.count, start + Self.perPage)
        guard start < end else { return [] }
        return (start..<end).map { ($0, shown[$0]) }
    }
    var onBuy: ((ShopItem.ID) -> Void)?
    var onRedeem: (() -> Void)?
    var onClose: (() -> Void)?

    private let u: CGFloat = 3              // 一个像素格 = 3pt
    private static let pad: CGFloat = 18
    private var pad: CGFloat { Self.pad }
    private let tabY: CGFloat = 53
    private let tabH: CGFloat = 24
    private let gridTop: CGFloat = 86       // 卡片从这里开始往下排
    private let gap: CGFloat = 8            // 卡片之间的空隙
    private let cardH: CGFloat = 108

    private func rebuildShown() {
        let visible = (info?.items ?? []).filter { !$0.hidden }
        shown = activeCategory == .all ? visible : visible.filter { $0.id.category == activeCategory }
        page = min(page, pageCount - 1)
    }

    private static func signature(of info: ShopInfo?, category: ShopItem.Category) -> String {
        guard let info else { return "nil" }
        var s = "\(info.fish)|\(category.rawValue)"
        for item in info.items where !item.hidden {
            s += "|\(item.id.rawValue):\(item.available ? 1 : 0):\(item.price ?? -1):\(item.levelText ?? ""):\(item.buttonTitle):\(item.detail)"
        }
        return s
    }
    private var hover: Target?
    private var pressed: Target?
    private var flashID: ShopItem.ID?       // 刚买完的那件，卡片描边闪一下
    private var flashTimer: Timer?

    /// 配色：和信息面板一样的木头 + 纸张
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
        static let muted = NSColor(rgb: 0xE4D3B6)        // 灰掉的按钮
        static let mutedShade = NSColor(rgb: 0xD2BE9C)
        static let flash = NSColor(rgb: 0xFFF0CF)        // 刚买完时卡片变亮一点
    }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: 排版（每张卡片、每个按钮在哪）

    private var cardW: CGFloat { ((bounds.width - pad * 2 - gap) / 2).rounded(.down) }

    /// 第 i 件商品的卡片：从左到右、从上到下排（i 是在所有商品里的第几个，换算成这一页上的位置）
    private func cardRect(_ i: Int) -> NSRect {
        let k = i % Self.perPage
        return NSRect(x: pad + CGFloat(k % 2) * (cardW + gap), y: gridTop + CGFloat(k / 2) * (cardH + gap), width: cardW, height: cardH)
    }

    private static let tabGap: CGFloat = 4
    private static let tabFont = InfoPanelView.font(11.5, .bold)

    /// 每个标签多宽：先量出字有多宽，剩下的地方平分。字长的标签宽一点，这样英文也放得下
    static func tabWidths(_ titles: [String]) -> [CGFloat] {
        let text = titles.map { NSAttributedString(string: $0, attributes: [.font: tabFont]).size().width }
        let room = size.width - pad * 2 - tabGap * CGFloat(titles.count - 1)
        let spare = (room - text.reduce(0, +)) / CGFloat(titles.count)
        return text.map { ($0 + spare).rounded(.down) }
    }

    /// 顶部分类标签栏，从左到右
    private var tabRects: [(cat: ShopItem.Category, rect: NSRect)] {
        let all = ShopItem.Category.allCases
        var x = pad
        return zip(all, Self.tabWidths(all.map(\.title))).map { cat, w in
            defer { x += w + Self.tabGap }
            return (cat, NSRect(x: x, y: tabY, width: w, height: tabH))
        }
    }

    /// 翻页那一行：‹ 和 › 两个小按钮，中间写"1 / 2"
    private var pagerY: CGFloat { gridTop + 4 * (cardH + gap) + 4 }
    private var prevRect: NSRect { NSRect(x: bounds.midX - 92, y: pagerY, width: 44, height: 26) }
    private var nextRect: NSRect { NSRect(x: bounds.midX + 48, y: pagerY, width: 44, height: 26) }

    /// 卡片最下面那条整宽的按钮
    private func buttonRect(_ i: Int) -> NSRect {
        let c = cardRect(i)
        return NSRect(x: c.minX + 3 * u, y: c.maxY - 3 * u - 30, width: c.width - 6 * u, height: 30)
    }

    private var closeRect: NSRect { NSRect(x: bounds.width - 33, y: 12, width: 21, height: 21) }
    private var redeemRect = NSRect.zero

    /// 买得起：能买（available）而且钱够（不要钱的也算）
    private func affordable(_ item: ShopItem) -> Bool { item.available && (item.price ?? 0) <= (info?.fish ?? 0) }

    /// 鼠标下面的可点击目标（灰掉的、钱不够的按钮不算，所以它们不会有悬停效果）
    private func target(at p: NSPoint) -> Target? {
        if closeRect.contains(p) { return .close }
        if redeemRect.contains(p) { return .redeem }
        if let tab = tabRects.first(where: { $0.rect.contains(p) }) { return .tab(tab.cat) }
        if pageCount > 1 {
            if prevRect.contains(p) { return page > 0 ? .prevPage : nil }
            if nextRect.contains(p) { return page < pageCount - 1 ? .nextPage : nil }
        }
        for (i, item) in pageItems where buttonRect(i).contains(p) {
            return affordable(item) ? .buy(i) : nil
        }
        return nil
    }

    // MARK: 画

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.imageInterpolation = .none
        let b = bounds

        // 外框：深色描边 → 木头 → 奶油色纸张
        fillCut(b, C.outline)
        fillCut(b.insetBy(dx: u, dy: u), C.wood)
        NSRect(x: b.minX + 2 * u, y: b.minY + u, width: b.width - 4 * u, height: u).paint(C.woodLight)   // 木框上沿的高光
        fillCut(b.insetBy(dx: 3 * u, dy: 3 * u), C.paper)

        // 标题 + 右边的小鱼干数量 + 兑换码按钮
        draw(L10n.tr("Fish Shop", "小鱼干商店", "小魚乾商店"), at: NSPoint(x: pad, y: pad - 2), font: InfoPanelView.font(20, .bold), color: C.text)
        drawCloseButton()
        guard let info else { return }
        let fish = NSAttributedString(string: "🐟 \(info.fish)", attributes: [.font: InfoPanelView.font(16, .bold), .foregroundColor: C.accentDark])
        let fishX = closeRect.minX - 12 - fish.size().width
        fish.draw(at: NSPoint(x: fishX, y: pad))
        let redeemLabel = NSAttributedString(
            string: L10n.tr("🎁 Redeem", "🎁 兑换码", "🎁 兌換碼"),
            attributes: [.font: InfoPanelView.font(12, .bold), .foregroundColor: C.text]
        )
        let redeemW = max(78, redeemLabel.size().width + 18)
        redeemRect = NSRect(x: fishX - 12 - redeemW, y: pad - 2, width: redeemW, height: 25)
        let down = pressed == .redeem && hover == .redeem
        fillCut(redeemRect, C.outline)
        let rInner = redeemRect.insetBy(dx: u, dy: u)
        rInner.paint(down ? C.buttonDown : (hover == .redeem ? C.buttonHover : C.button))
        if !down {
            NSRect(x: rInner.minX, y: rInner.maxY - u, width: rInner.width, height: u).paint(C.buttonShade)
        }
        let rs = redeemLabel.size()
        redeemLabel.draw(at: NSPoint(x: redeemRect.midX - rs.width / 2, y: redeemRect.midY - rs.height / 2 - (down ? 0 : 1)))
        // 标题下面一条像素虚线，把头部和分类标签分开
        var x = pad
        while x + u <= b.width - pad {
            NSRect(x: x, y: 45, width: u, height: u).paint(C.paperDark)
            x += 2 * u
        }

        drawCategoryTabs()
        for (i, item) in pageItems { drawCard(item, index: i, fish: info.fish) }
        if pageCount > 1 { drawPager() }
    }

    private func drawCategoryTabs() {
        for (cat, r) in tabRects {
            let active = cat == activeCategory
            let hovered = hover == .tab(cat)
            fillCut(r, active ? C.accentDark : C.outline)
            let inner = r.insetBy(dx: u, dy: u)
            inner.paint(active ? C.accent : (hovered ? C.buttonHover : C.paperDark))
            let label = NSAttributedString(string: cat.title, attributes: [.font: Self.tabFont, .foregroundColor: active ? NSColor.white : C.text])
            let s = label.size()
            label.draw(at: NSPoint(x: r.midX - s.width / 2, y: r.midY - s.height / 2 - 0.5))
        }
    }

    /// 翻页：‹ 1 / 2 ›（到头了那边的箭头变灰）
    private func drawPager() {
        let label = NSAttributedString(string: "\(page + 1) / \(pageCount)",
                                       attributes: [.font: InfoPanelView.font(14, .bold), .foregroundColor: C.text])
        let s = label.size()
        label.draw(at: NSPoint(x: bounds.midX - s.width / 2, y: pagerY + 13 - s.height / 2))
        drawArrow(prevRect, left: true, enabled: page > 0, target: .prevPage)
        drawArrow(nextRect, left: false, enabled: page < pageCount - 1, target: .nextPage)
    }

    /// 一个小按钮，里面是像素画的箭头
    private func drawArrow(_ r: NSRect, left: Bool, enabled: Bool, target: Target) {
        let down = pressed == target && hover == target
        fillCut(r, C.outline)
        let inner = r.insetBy(dx: u, dy: u)
        let fill: NSColor = !enabled ? C.muted : (down ? C.buttonDown : (hover == target ? C.buttonHover : C.button))
        inner.paint(fill)
        if !down { NSRect(x: inner.minX, y: inner.maxY - u, width: inner.width, height: u).paint(enabled ? C.buttonShade : C.mutedShade) }
        let color: NSColor = enabled ? C.text : C.sub
        let cx = r.midX.rounded() - u / 2
        let cy = r.midY.rounded() - u / 2 - (down ? 0 : 1)
        for i in -2...2 {
            let dx = CGFloat(2 - abs(i)) * u * (left ? -1 : 1) + (left ? u : -u)
            NSRect(x: cx + dx, y: cy + CGFloat(i) * u, width: u, height: u).paint(color)
        }
    }

    /// 换一个分类标签，从第一页看起
    func select(_ cat: ShopItem.Category) {
        guard cat != activeCategory else { return }
        activeCategory = cat
        page = 0
        lastSignature = Self.signature(of: info, category: activeCategory)
        rebuildShown()
        needsDisplay = true
    }

    /// 翻几页（负数往前翻）
    fileprivate func turnPage(_ delta: Int) {
        page = min(max(page + delta, 0), pageCount - 1)
        needsDisplay = true
    }

    private func drawCard(_ item: ShopItem, index i: Int, fish: Int) {
        let c = cardRect(i)
        let flashing = flashID == item.id
        // 卡片：描边 + 深一点的纸（刚买完时描边变橙、纸变亮）
        fillCut(c, flashing ? C.accent : C.outline)
        fillCut(c.insetBy(dx: u, dy: u), flashing ? C.flash : C.paperDark)

        // 左边的图标框，图标用整数倍放大、居中
        let box = NSRect(x: c.minX + 3 * u, y: c.minY + 3 * u, width: 48, height: 48)
        fillCut(box, C.outline)
        fillCut(box.insetBy(dx: u, dy: u), C.paper)
        if let img = item.icon {
            let w = CGFloat(img.width), h = CGFloat(img.height)
            let k: CGFloat = (w * 3 <= 42 && h * 3 <= 42) ? 3 : ((w * 2 <= 42 && h * 2 <= 42) ? 2 : 1)
            let r = NSRect(x: (box.midX - w * k / 2).rounded(), y: (box.midY - h * k / 2).rounded(), width: w * k, height: h * k)
            NSImage(cgImage: img, size: r.size).draw(in: r, from: .zero, operation: .sourceOver, fraction: 1,
                                                    respectFlipped: true, hints: [.interpolation: NSNumber(value: NSImageInterpolation.none.rawValue)])
        }

        // 右上角的小标签（Lv 2/5 之类）
        let left = box.maxX + 9
        var nameRight = c.maxX - 3 * u
        if let level = item.levelText {
            let chipText = NSAttributedString(string: level, attributes: [.font: InfoPanelView.font(11, .bold), .foregroundColor: NSColor.white])
            let s = chipText.size()
            let chip = NSRect(x: c.maxX - 3 * u - (s.width + 14).rounded(), y: c.minY + 3 * u, width: (s.width + 14).rounded(), height: 18)
            fillCut(chip, C.accentDark)
            fillCut(chip.insetBy(dx: u, dy: u), C.accent)
            chipText.draw(at: NSPoint(x: chip.minX + 7, y: chip.midY - s.height / 2))
            nameRight = chip.minX - 6
        }

        // 名字（一行，太长就省略号）
        let one = NSMutableParagraphStyle()
        one.lineBreakMode = .byTruncatingTail
        NSAttributedString(string: item.name, attributes: [.font: InfoPanelView.font(15, .bold), .foregroundColor: C.text, .paragraphStyle: one])
            .draw(with: NSRect(x: left, y: c.minY + 8, width: max(20, nameRight - left), height: 20),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])

        // 说明：最多两行，固定行高，超出的用省略号
        let para = NSMutableParagraphStyle()
        para.minimumLineHeight = 14
        para.maximumLineHeight = 14
        NSAttributedString(string: item.detail, attributes: [.font: InfoPanelView.font(11, .medium), .foregroundColor: C.sub, .paragraphStyle: para])
            .draw(with: NSRect(x: left, y: c.minY + 32, width: c.maxX - 3 * u - left, height: 29),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])

        drawBuyButton(item, index: i, fish: fish)
    }

    /// 三种按钮：能买（会有悬停/按下效果）、钱不够（粉色，"还差 N 条"）、不能买（灰掉）
    private func drawBuyButton(_ item: ShopItem, index i: Int, fish: Int) {
        let r = buttonRect(i)
        let me = Target.buy(i)
        let poor = item.available && (item.price ?? 0) > fish
        let down = pressed == me && hover == me
        let fill: NSColor, shade: NSColor, textColor: NSColor, label: String
        if !item.available {
            (fill, shade, textColor, label) = (C.muted, C.mutedShade, C.sub, item.buttonTitle)
        } else if poor {
            let n = (item.price ?? 0) - fish
            (fill, shade, textColor) = (C.muted, C.mutedShade, C.sub)
            label = L10n.tr("Need \(n) more", "还差 \(n) 条", "還差 \(n) 條")
        } else {
            fill = down ? C.buttonDown : (hover == me ? C.buttonHover : C.button)
            (shade, textColor) = (C.buttonShade, C.text)
            label = item.buttonTitle + (item.price.map { " · 🐟 \($0)" } ?? "")
        }
        fillCut(r, C.outline)
        let inner = r.insetBy(dx: u, dy: u)
        inner.paint(fill)
        if !down { NSRect(x: inner.minX, y: inner.maxY - u, width: inner.width, height: u).paint(shade) }   // 按钮的"厚度"
        let text = NSAttributedString(string: label, attributes: [.font: InfoPanelView.font(13, .bold), .foregroundColor: textColor])
        let s = text.size()
        text.draw(at: NSPoint(x: r.midX - s.width / 2, y: r.midY - s.height / 2 + (down ? 1 : -1.5)))
    }

    /// 右上角的像素 ×
    private func drawCloseButton() {
        let r = closeRect
        let color = hover == .close ? C.accentDark : C.sub
        for i in 1...5 {
            NSRect(x: r.minX + CGFloat(i) * u, y: r.minY + CGFloat(i) * u, width: u, height: u).paint(color)
            NSRect(x: r.minX + CGFloat(6 - i) * u, y: r.minY + CGFloat(i) * u, width: u, height: u).paint(color)
        }
    }

    // MARK: 刚买完的闪光

    /// 让某件商品的卡片亮 0.4 秒
    func flash(_ id: ShopItem.ID) {
        flashID = id
        needsDisplay = true
        flashTimer?.invalidate()
        flashTimer = makeTimer(0.4, repeats: false) { [weak self] in self?.endFlash() }
    }

    private func endFlash() {
        flashID = nil
        flashTimer = nil
        needsDisplay = true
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

    // MARK: 鼠标（按下 / 抬起 / 悬停）

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        // .activeAlways：App 不在前台也能收到鼠标移动
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseMoved(with event: NSEvent) { setHover(target(at: convert(event.locationInWindow, from: nil))) }
    override func mouseExited(with event: NSEvent) { setHover(nil) }
    override func mouseDragged(with event: NSEvent) { setHover(target(at: convert(event.locationInWindow, from: nil))) }

    override func mouseDown(with event: NSEvent) {
        pressed = target(at: convert(event.locationInWindow, from: nil))
        hover = pressed
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        let t = target(at: convert(event.locationInWindow, from: nil))
        let wasPressed = pressed
        pressed = nil
        needsDisplay = true
        guard let t, t == wasPressed else { return }
        switch t {
        case .tab(let cat):
            select(cat)
        case .close: onClose?()
        case .redeem: onRedeem?()
        case .buy(let i):
            if i < shown.count { onBuy?(shown[i].id) }
        case .prevPage: turnPage(-1)
        case .nextPage: turnPage(1)
        }
    }

    override func rightMouseDown(with event: NSEvent) {}      // 在面板上右键什么都不做

    private func setHover(_ t: Target?) {
        if t != hover {
            hover = t
            needsDisplay = true
        }
    }
}

#if canImport(AppKit) && !WINSHIM
extension ShopPanelView {
    /// 开发用：把面板画成一张 PNG（不弹窗），给预览用
    @MainActor static func exportPreview(info: ShopInfo, page: Int = 0, to path: String) {
        let view = ShopPanelView(frame: NSRect(origin: .zero, size: size))
        view.info = info
        view.turnPage(page)
        // 自己建一张 2 倍像素的画布：size 还是 pt，像素数翻倍，画出来就是 Retina 清晰度
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = size
        view.cacheDisplay(in: view.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: path))
        }
    }
}
#endif
