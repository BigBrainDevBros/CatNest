import AppKit

/// 新手教程的一步：标题、说明，还有气泡要指着谁
struct TutorialStep {
    enum Target { case cat, feeders, treats, cabinet }
    var target: Target
    var title: String
    var body: String

    /// 全部步骤。catName = 第一只猫的名字
    static func all(catName: String) -> [TutorialStep] {
        [
            TutorialStep(target: .cat,
                         title: L10n.tr("Welcome to CatNest!", "欢迎来到 CatNest！", "歡迎來到 CatNest！"),
                         body: L10n.tr("This is \(catName). It lives on top of your Dock: it walks, sits, naps and hops onto your windows all by itself.",
                                       "这是\(catName)，它住在你的 Dock 上面，会自己走、坐、睡觉，还会跳到你的窗口上。",
                                       "這是\(catName)，牠住在你的 Dock 上面，會自己走、坐、睡覺，還會跳到你的視窗上。")),
            TutorialStep(target: .cat,
                         title: L10n.tr("Pet it", "摸摸它", "摸摸牠"),
                         body: L10n.tr("Click: hearts.\nHold still: stroke its fur.\nScroll on it: belly rub.\nDrag: pick it up and put it anywhere.",
                                       "单击：冒爱心。\n按住不动：顺毛。\n在它身上滚滚轮：揉肚皮。\n按住拖动：把它拎起来，放到哪都行。",
                                       "點一下：冒愛心。\n按住不動：順毛。\n在牠身上滾滾輪：揉肚皮。\n按住拖曳：把牠拎起來，放到哪都行。")),
            TutorialStep(target: .feeders,
                         title: L10n.tr("Food and water", "吃饭喝水", "吃飯喝水"),
                         body: L10n.tr("When hungry or thirsty it comes here on its own. If the bowl or the fountain runs low, click it to refill.",
                                       "饿了、渴了，它会自己走过来吃喝。碗或饮水机快空了，点一下就加满。",
                                       "餓了、渴了，牠會自己走過來吃喝。碗或飲水機快空了，點一下就加滿。")),
            TutorialStep(target: .treats,
                         title: L10n.tr("Treats", "猫条", "貓條"),
                         body: L10n.tr("Three treat sticks arrive on this shelf every day. Click the shelf to drop one, or drag one onto the cat. It will be very, very happy.",
                                       "这个架子上每天有三根猫条。点一下架子让它掉到地上，或者按住拖到猫身上。吃完它会特别特别开心。",
                                       "這個架子上每天有三根貓條。點一下架子讓它掉到地上，或者按住拖到貓身上。吃完牠會特別特別開心。")),
            TutorialStep(target: .cabinet,
                         title: L10n.tr("Toy cabinet", "玩具柜", "玩具櫃"),
                         body: L10n.tr("Click the cabinet to open it and drag toys out. Drop a toy on the cat and it starts playing right away. There are ten toys, each played differently.",
                                       "点一下柜子打开，把玩具拖出来。把玩具扔到猫身上，它马上就开始玩。一共十个玩具，玩法都不一样。",
                                       "點一下櫃子打開，把玩具拖出來。把玩具丟到貓身上，牠馬上就開始玩。一共十個玩具，玩法都不一樣。")),
            TutorialStep(target: .cat,
                         title: L10n.tr("One more thing", "最后", "最後"),
                         body: L10n.tr("Right-click the cat for its card: stats, adopting a second cat, renaming, size. The paw in the menu bar has the rest. The longer you keep it company, the bigger it grows and the closer you get.",
                                       "在猫身上右键，可以看状态、领养第二只、改名、调大小。菜单栏的猫爪图标里还有别的功能。陪得越久，它长得越大，也越亲你。",
                                       "在貓身上按右鍵，可以看狀態、領養第二隻、改名、調大小。選單列的貓爪圖示裡還有別的功能。陪得越久，牠長得越大，也越親你。")),
        ]
    }
}

/// 新手教程：一个像素风的小气泡，一步一步指着猫、碗、猫条架子、玩具柜讲解。
/// 只在第一次打开 App 时自动出现；之后可以在菜单栏里再看一遍。
@MainActor
final class TutorialController: NSObject {
    /// 气泡要指的东西现在在屏幕上哪里（由 AppDelegate 提供）；拿不到就是 nil
    var targetFrame: (@MainActor (TutorialStep.Target) -> CGRect?)?
    /// 看完或者跳过了
    var onFinish: (@MainActor () -> Void)?

    private let panel: PetPanel
    private let view: TutorialView
    private var steps: [TutorialStep] = []
    private var index = 0
    private var timer: Timer?

    override init() {
        view = TutorialView(frame: NSRect(origin: .zero, size: TutorialView.size))
        panel = PetPanel(size: TutorialView.size, level: PetPanel.Layer.menu)
        super.init()
        panel.contentView = view
        panel.ignoresMouseEvents = false
        panel.hasShadow = true
        view.onNext = { [unowned self] in self.next() }
        view.onSkip = { [unowned self] in self.finish() }
    }

    var isVisible: Bool { panel.isVisible }

    func start(catName: String) {
        steps = TutorialStep.all(catName: catName)
        index = 0
        Log.debug("新手教程开始")
        showStep()
        if timer == nil {
            // 猫会走动，气泡每 0.25 秒跟一下
            let t = Timer(timeInterval: 0.25, target: self, selector: #selector(follow), userInfo: nil, repeats: true)
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            panel.animator().alphaValue = 1
        }
    }

    private func showStep() {
        let step = steps[index]
        view.step = step
        view.index = index
        view.count = steps.count
        Log.debug("新手教程 \(index + 1)/\(steps.count)：\(step.title)")
        place()
    }

    private func next() {
        if index + 1 < steps.count {
            index += 1
            showStep()
        } else {
            finish()
        }
    }

    private func finish() {
        guard panel.isVisible else { return }
        Log.debug("新手教程结束")
        timer?.invalidate()
        timer = nil
        panel.orderOut(nil)
        onFinish?()
    }

    @objc private func follow() { place() }

    /// --debug-tutorial：每 2 秒自己点一次"下一步"，一直点到结束（测试用）
    func autoAdvance() {
        Task { @MainActor in
            for _ in 0..<steps.count {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                Log.debug("气泡位置 \(Int(panel.frame.minX)),\(Int(panel.frame.minY))，尖角 \(view.arrowX.map { String(Int($0)) } ?? "无")")
                next()
            }
        }
    }

    /// 把气泡摆到目标的正上方，小尖角指着它；上面放不下就摆到下面
    private func place() {
        guard !steps.isEmpty else { return }
        let size = TutorialView.size
        let main = NSScreen.screens.first?.visibleFrame ?? .zero
        // 找不到目标（比如猫被隐藏了）：摆在主屏幕下方中间，不画尖角
        guard let target = targetFrame?(steps[index].target) else {
            view.arrowX = nil
            panel.setFrameOrigin(NSPoint(x: (main.midX - size.width / 2).rounded(), y: (main.minY + 80).rounded()))
            return
        }
        let vf = (NSScreen.screens.first { $0.frame.contains(CGPoint(x: target.midX, y: target.midY)) }
                  ?? NSScreen.screens.first)?.visibleFrame ?? main
        var y = target.maxY + 4
        var below = false
        if y + size.height > vf.maxY - 4 {
            y = target.minY - size.height - 4
            below = true
        }
        let x = clamp(target.midX - size.width / 2, vf.minX + 8, max(vf.minX + 8, vf.maxX - size.width - 8))
        view.arrowBelowCard = !below
        view.arrowX = clamp(target.midX - x, 30, size.width - 30)
        let origin = NSPoint(x: x.rounded(), y: y.rounded())
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
    }
}

/// 气泡本身：木框 + 纸张 + 小尖角，全部用代码画。
final class TutorialView: NSView {
    static let arrow: CGFloat = 12                  // 上下各留出画尖角的地方
    static let size = NSSize(width: 312, height: 192 + arrow * 2)

    var step: TutorialStep? { didSet { needsDisplay = true } }
    var index = 0
    var count = 1
    /// 尖角的横向位置（相对气泡左边）；nil = 不画
    var arrowX: CGFloat? { didSet { if arrowX != oldValue { needsDisplay = true } } }
    /// true = 尖角在卡片下面（气泡在目标上方）
    var arrowBelowCard = true { didSet { if arrowBelowCard != oldValue { needsDisplay = true } } }
    var onNext: (() -> Void)?
    var onSkip: (() -> Void)?

    private enum Button { case next, skip }
    private let u: CGFloat = 3
    private let pad: CGFloat = 18
    private var hover: Button?
    private var pressed: Button?

    private enum C {
        static let outline = NSColor(rgb: 0x2B2228)
        static let wood = NSColor(rgb: 0xB07A4F)
        static let woodLight = NSColor(rgb: 0xD29A68)
        static let paper = NSColor(rgb: 0xFFF4DF)
        static let text = NSColor(rgb: 0x4A3020)
        static let sub = NSColor(rgb: 0x93714F)
        static let accent = NSColor(rgb: 0xF0A04B)
        static let accentDark = NSColor(rgb: 0xC46F2A)
        static let button = NSColor(rgb: 0xFFE2A8)
        static let buttonHover = NSColor(rgb: 0xFFEDC8)
        static let buttonDown = NSColor(rgb: 0xF2C97A)
        static let buttonShade = NSColor(rgb: 0xE5B565)
        static let dot = NSColor(rgb: 0xE0C9A0)
    }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// 卡片（不算尖角）
    private var card: NSRect { bounds.insetBy(dx: 0, dy: Self.arrow) }
    private var isLast: Bool { index + 1 >= count }

    private func rect(for button: Button) -> NSRect {
        let c = card
        switch button {
        case .next: return NSRect(x: c.maxX - pad - 118, y: c.maxY - pad - 30, width: 118, height: 32)
        case .skip: return NSRect(x: c.minX + pad, y: c.maxY - pad - 30, width: 64, height: 32)
        }
    }

    private func title(for button: Button) -> String {
        switch button {
        case .next: return isLast ? L10n.tr("Let's play!", "开始玩吧！", "開始玩吧！") : L10n.tr("Next ▸", "下一步 ▸", "下一步 ▸")
        case .skip: return L10n.tr("Skip", "跳过", "跳過")
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.imageInterpolation = .none
        let c = card

        // 小尖角：一层一层变窄的像素台阶（先画，卡片会盖住它的根部）
        if let ax = arrowX {
            let x = (ax / u).rounded() * u
            for i in 0..<4 {
                let half = CGFloat(4 - i) * u
                let y = arrowBelowCard ? c.maxY - u + CGFloat(i) * u : c.minY - CGFloat(i) * u
                NSRect(x: x - half - u, y: y, width: half * 2 + 2 * u, height: u).paint(C.outline)
                NSRect(x: x - half, y: y, width: half * 2, height: u).paint(C.wood)
            }
        }

        fillCut(c, C.outline)
        fillCut(c.insetBy(dx: u, dy: u), C.wood)
        NSRect(x: c.minX + 2 * u, y: c.minY + u, width: c.width - 4 * u, height: u).paint(C.woodLight)
        fillCut(c.insetBy(dx: 3 * u, dy: 3 * u), C.paper)

        guard let step else { return }

        // 标题
        NSAttributedString(string: step.title, attributes: [.font: InfoPanelView.font(17, .bold), .foregroundColor: C.text])
            .draw(at: NSPoint(x: c.minX + pad, y: c.minY + pad - 2))

        // 进度小圆点：走到第几步，第几个就是橙色
        for i in 0..<count {
            let d = NSRect(x: c.maxX - pad - CGFloat(count - i) * 12 + 6, y: c.minY + pad + 5, width: 6, height: 6)
            d.paint(i == index ? C.accent : C.dot)
        }

        // 说明文字（自动换行）
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 3
        let body = NSAttributedString(string: step.body, attributes: [.font: InfoPanelView.font(13, .medium), .foregroundColor: C.text,
                                                                      .paragraphStyle: style])
        body.draw(with: NSRect(x: c.minX + pad, y: c.minY + pad + 26, width: c.width - pad * 2, height: 104),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])

        drawButton(.skip)
        drawButton(.next)
    }

    private func drawButton(_ button: Button) {
        let r = rect(for: button)
        let down = pressed == button && hover == button
        if button == .skip {                        // "跳过"只是一行小字，不抢眼
            let text = NSAttributedString(string: title(for: button),
                                          attributes: [.font: InfoPanelView.font(12, .medium),
                                                       .foregroundColor: hover == button ? C.accentDark : C.sub])
            text.draw(at: NSPoint(x: r.minX, y: r.midY - text.size().height / 2))
            return
        }
        fillCut(r, C.outline)
        let inner = r.insetBy(dx: u, dy: u)
        inner.paint(down ? C.buttonDown : (hover == button ? C.buttonHover : C.button))
        if !down { NSRect(x: inner.minX, y: inner.maxY - u, width: inner.width, height: u).paint(C.buttonShade) }
        let text = NSAttributedString(string: title(for: button), attributes: [.font: InfoPanelView.font(13, .bold), .foregroundColor: C.text])
        let s = text.size()
        text.draw(at: NSPoint(x: r.midX - s.width / 2, y: r.midY - s.height / 2 - (down ? -1 : 1.5)))
    }

    /// 填一个四个角各切掉一格的矩形
    private func fillCut(_ r: NSRect, _ color: NSColor) {
        color.setFill()
        NSRect(x: r.minX + u, y: r.minY, width: r.width - 2 * u, height: r.height).fill()
        NSRect(x: r.minX, y: r.minY + u, width: r.width, height: r.height - 2 * u).fill()
    }

    // MARK: 鼠标

    private func button(at p: NSPoint) -> Button? {
        if rect(for: .next).contains(p) { return .next }
        if rect(for: .skip).insetBy(dx: -6, dy: 0).contains(p) { return .skip }
        return nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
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
        let was = pressed
        pressed = nil
        needsDisplay = true
        guard let b, b == was else { return }
        if b == .next { onNext?() } else { onSkip?() }
    }

    override func rightMouseDown(with event: NSEvent) {}

    private func setHover(_ b: Button?) {
        if b != hover {
            hover = b
            needsDisplay = true
        }
    }
}
