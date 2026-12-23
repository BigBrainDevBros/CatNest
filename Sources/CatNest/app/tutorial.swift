#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 新手教程的一步：标题、说明，还有气泡要指着谁
struct TutorialStep {
    // visitor：送走后回来做客的宠物；pet：开局选的第一只动物（狗、蛇、鱼缸，见 Starter.swift）
    enum Target { case cat, feeders, treats, cabinet, menuBar, stray, visitor, pet }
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
                         body: L10n.tr("When hungry or thirsty it comes here on its own. Click the bowl or the fountain to refill it. Drag kibble out of the bowl to hand-feed your cat.",
                                       "饿了、渴了，它会自己走过来吃喝。点一下碗或饮水机就加满。按住碗往外拖，能抓一撮猫粮亲手喂它。",
                                       "餓了、渴了，牠會自己走過來吃喝。點一下碗或飲水機就加滿。按住碗往外拖，能抓一撮貓糧親手餵牠。")),
            TutorialStep(target: .treats,
                         title: L10n.tr("Treats", "猫条", "貓條"),
                         body: L10n.tr("Three treat sticks arrive on this shelf every day. Click the shelf to drop one, or drag one onto the cat. When it's empty, click again to buy one for 30 fish treats.",
                                       "这个架子上每天有三根猫条。点一下架子让它掉到地上，或者按住拖到猫身上。架子空了再点，可以花 30 条小鱼干买一根。",
                                       "這個架子上每天有三根貓條。點一下架子讓它掉到地上，或者按住拖到貓身上。架子空了再點，可以花 30 條小魚乾買一根。")),
            TutorialStep(target: .cabinet,
                         title: L10n.tr("Toy cabinet", "玩具柜", "玩具櫃"),
                         body: L10n.tr("Click to open it and drag toys out; drop one on the cat to play right away. Faded toys are locked: click one to unlock it with fish treats.",
                                       "点一下打开，把玩具拖出来；扔到猫身上它马上开始玩。颜色很淡的玩具还没解锁，点一下就能用小鱼干换。",
                                       "點一下打開，把玩具拖出來；丟到貓身上牠馬上開始玩。顏色很淡的玩具還沒解鎖，點一下就能用小魚乾換。")),
            TutorialStep(target: .menuBar,
                         title: L10n.tr("Fish and the shop", "小鱼干和商店", "小魚乾和商店"),
                         body: L10n.tr("Company, petting, play and treats all earn fish treats. Spend them in the Fish Shop in the menu bar paw: an auto feeder, a cat tree and more. The Cat Diary is there too.",
                                       "陪着它、摸它、陪它玩、喂猫条，都会攒下小鱼干。点菜单栏的猫爪，打开小鱼干商店，能买自动喂食器、猫爬架……那里还有一本猫日记。",
                                       "陪著牠、摸牠、陪牠玩、餵貓條，都會攢下小魚乾。點選單列的貓爪，打開小魚乾商店，能買自動餵食器、貓爬架……那裡還有一本貓日記。")),
            TutorialStep(target: .cat,
                         title: L10n.tr("Every cat is different", "每只猫都不一样", "每隻貓都不一樣"),
                         body: L10n.tr("Right-click the cat for its card: its two personality traits, stats, renaming, and buttons to send it playing or hide it. Adopting a second cat and changing size are in the paw menu. Each cat also has a favourite toy for you to discover.",
                                       "在猫身上右键打开它的卡片：两个性格、各种状态，还能改名、叫它去玩、把它藏起来。领养第二只和调大小在猫爪菜单里。每只猫还有一个最爱的玩具，等你自己发现。",
                                       "在貓身上按右鍵打開牠的卡片：兩個性格、各種狀態，還能改名、叫牠去玩、把牠藏起來。領養第二隻和調大小在貓爪選單裡。每隻貓還有一個最愛的玩具，等你自己發現。")),
            TutorialStep(target: .cat,
                         title: L10n.tr("Growing up", "长大以后", "長大以後"),
                         body: L10n.tr("The longer you keep it company, the bigger it grows and the closer you get. A male and a female adult can have kittens.",
                                       "陪得越久，它长得越大，也越亲你。一公一母两只成年猫会生小猫。",
                                       "陪得越久，牠長得越大，也越親你。一公一母兩隻成年貓會生小貓。")),
        ]
    }
}

extension TutorialStep {
    /// 按开局选的动物给出教程。选猫就是原来那套；选别的，前几步讲它，后面讲商店和流浪猫
    static func all(starter: StarterPet, petName: String) -> [TutorialStep] {
        switch starter {
        case .cat:
            return all(catName: petName)
        case .dog:
            return [welcome(petName, kind: starter)] + dogSteps(petName) + [shopStep, strayStep]
        case .snake, .aquarium, .tiger:
            return [welcome(petName, kind: starter), careStep(starter)] + [shopStep, strayStep]
        }
    }

    /// 第一页：介绍它
    private static func welcome(_ name: String, kind: StarterPet) -> TutorialStep {
        let body: String
        switch kind {
        case .dog:
            body = L10n.tr("This is \(name), your puppy. It lives on top of your Dock: it trots around, sniffs, naps and plays all by itself.",
                           "这是\(name)，你的小狗。它住在你的 Dock 上面，会自己溜达、东闻西闻、睡觉和玩耍。",
                           "這是\(name)，你的小狗。牠住在你的 Dock 上面，會自己溜達、東聞西聞、睡覺和玩耍。")
        case .snake:
            body = L10n.tr("This is \(name), your snake. It is calm and curious, and loves a warm, quiet corner of your desk.",
                           "这是\(name)，你的小蛇。它安静又好奇，最喜欢桌面上暖暖的、安静的角落。",
                           "這是\(name)，你的小蛇。牠安靜又好奇，最喜歡桌面上暖暖的、安靜的角落。")
        case .tiger:
            body = L10n.tr("This is \(name), your tiger cub. It looks fierce, but it is a big sleepy cat at heart: it naps, grooms and pounces on toys.",
                           "这是\(name)，你的小老虎。看着威风，其实是只大猫咪：爱睡觉、爱舔爪子、爱扑玩具。",
                           "這是\(name)，你的小老虎。看著威風，其實是隻大貓咪：愛睡覺、愛舔爪子、愛撲玩具。")
        default:
            body = L10n.tr("This is your fish tank. \(name) live inside. Watch them swim whenever you need a little calm.",
                           "这是你的鱼缸，里面住着\(name)。想静一静的时候，看它们游一会儿吧。",
                           "這是你的魚缸，裡面住著\(name)。想靜一靜的時候，看牠們游一會兒吧。")
        }
        return TutorialStep(target: .pet, title: L10n.tr("Welcome to CatNest!", "欢迎来到 CatNest！", "歡迎來到 CatNest！"), body: body)
    }

    private static func dogSteps(_ name: String) -> [TutorialStep] {
        [
            TutorialStep(target: .pet,
                         title: L10n.tr("Pet it", "摸摸它", "摸摸牠"),
                         body: L10n.tr("Click: hearts and a happy hop.\nDrag: pick it up and put it anywhere.\nRight-click: its card, with treats, brushing, belly rubs and tricks.",
                                       "单击：冒爱心，开心地蹦一下。\n按住拖动：把它拎起来，放到哪都行。\n右键：打开它的卡片，能喂零食、梳毛、揉肚皮、学技能。",
                                       "點一下：冒愛心，開心地蹦一下。\n按住拖曳：把牠拎起來，放到哪都行。\n右鍵：打開牠的卡片，能餵零食、梳毛、揉肚皮、學技能。")),
            TutorialStep(target: .pet,
                         title: L10n.tr("Walks", "散步", "散步"),
                         body: L10n.tr("When \(name) holds its leash, it wants to go out. Click it (or use the menu bar paw) for a walk in the park, and find fish treats on the way.",
                                       "\(name)叼着牵引绳的时候，就是想出门啦。点它一下（或者在菜单栏猫爪里），带它去公园散步，路上还能捡小鱼干。",
                                       "\(name)叼著牽引繩的時候，就是想出門啦。點牠一下（或者在選單列貓爪裡），帶牠去公園散步，路上還能撿小魚乾。")),
        ]
    }

    private static func careStep(_ kind: StarterPet) -> TutorialStep {
        TutorialStep(target: .pet,
                     title: L10n.tr("Say hello", "打个招呼", "打個招呼"),
                     body: kind == .tiger
                        ? L10n.tr("Click it for a happy purr, scroll on it to scratch its chin, and right-click it for treats. Drag it anywhere you like.",
                                  "点它一下，它会开心地眯眼；在它身上滚动滚轮是挠下巴；右键能喂零食。按住还能把它拎起来。",
                                  "點牠一下，牠會開心地瞇眼；在牠身上捲動滾輪是撓下巴；右鍵能餵零食。按住還能把牠拎起來。")
                        : kind == .snake
                        ? L10n.tr("Click it to say hi, and right-click it to see how it is doing. It likes a gentle, quiet friend.",
                                  "点它一下打个招呼，右键可以看看它过得怎么样。它喜欢温柔、安静的朋友。",
                                  "點牠一下打個招呼，右鍵可以看看牠過得怎麼樣。牠喜歡溫柔、安靜的朋友。")
                        : L10n.tr("Click the tank to say hi, and right-click it to see how everyone is doing. The fish love a calm, steady friend.",
                                  "点鱼缸打个招呼，右键可以看看大家过得怎么样。小鱼喜欢安安静静陪着它们的朋友。",
                                  "點魚缸打個招呼，右鍵可以看看大家過得怎麼樣。小魚喜歡安安靜靜陪著牠們的朋友。"))
    }

    private static var shopStep: TutorialStep {
        TutorialStep(target: .menuBar,
                     title: L10n.tr("Fish and the shop", "小鱼干和商店", "小魚乾和商店"),
                     body: L10n.tr("Keeping your pets company earns fish treats. Spend them in the Fish Shop in the menu bar paw. You can try the Fullscreen Room and play together from there too.",
                                   "陪着你的宠物就会攒下小鱼干。点菜单栏的猫爪，打开小鱼干商店；全屏小屋和\"一起玩\"也在那里。",
                                   "陪著你的寵物就會攢下小魚乾。點選單列的貓爪，打開小魚乾商店；全螢幕小屋和「一起玩」也在那裡。"))
    }

    private static var strayStep: TutorialStep {
        TutorialStep(target: .feeders,
                     title: L10n.tr("Visitors", "有客人来", "有客人來"),
                     body: L10n.tr("Now and then a stray cat drops by. Keep the bowl and fountain filled: feed it and it comes back more often. Right-click it to take it in.",
                                   "时不时会有流浪猫来串门。碗和饮水机记得加满：喂过它，它会常来；右键它就能收养，家里就有猫啦。",
                                   "時不時會有流浪貓來串門。碗和飲水機記得加滿：餵過牠，牠會常來；右鍵牠就能收養，家裡就有貓啦。"))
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
    private var isNote = false

    /// 弹一张只有一页的小纸条（小鱼干不够……），用的是和教程一样的气泡
    func showNote(title: String, body: String, target: TutorialStep.Target, button: String) {
        guard !panel.isVisible || isNote else { return }      // 教程正开着就不打扰
        isNote = true
        steps = [TutorialStep(target: target, title: title, body: body)]
        index = 0
        view.lastButtonTitle = button
        view.step = steps[0]
        view.index = 0
        view.count = 1
        place()
        startFollowing()
        panel.alphaValue = 1
        panel.orderFrontRegardless()
    }

    private func startFollowing() {
        guard timer == nil else { return }
        timer = makeTimer(0.25) { [unowned self] in self.follow() }
    }

    func start(catName: String) {
        start(steps: TutorialStep.all(catName: catName))
    }

    /// 按给定的步骤开始（开局选了狗、蛇、鱼缸时用另一套，见 TutorialStep.all(starter:petName:)）
    func start(steps newSteps: [TutorialStep]) {
        guard !newSteps.isEmpty else { return }
        steps = newSteps
        index = 0
        isNote = false
        view.lastButtonTitle = nil
        Log.debug("新手教程开始")
        showStep()
        startFollowing()                    // 猫会走动，气泡每 0.25 秒跟一下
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
        if isNote {                         // 只是一张纸条：关掉就行，不算"看完教程"
            isNote = false
            return
        }
        onFinish?()
    }

    private func follow() { place() }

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
    /// 最后一页的按钮上写什么；nil = "开始玩吧！"
    var lastButtonTitle: String?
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
        case .next: return isLast ? (lastButtonTitle ?? L10n.tr("Let's play!", "开始玩吧！", "開始玩吧！")) : L10n.tr("Next ▸", "下一步 ▸", "下一步 ▸")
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

        // 进度小圆点：走到第几步，第几个就是橙色（只有一页的纸条不画）
        for i in 0..<(count > 1 ? count : 0) {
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

        if count > 1 { drawButton(.skip) }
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
        if count > 1, rect(for: .skip).insetBy(dx: -6, dy: 0).contains(p) { return .skip }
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
