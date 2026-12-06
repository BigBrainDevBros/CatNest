import AppKit

/// 菜单里要显示的信息（由 AppDelegate 提供）
struct MenuInfo {
    var title: String
    var coatLine: String
    var companionLine: String
    var growthLine: String
    var fedLine: String
    var isHidden: Bool
    // 下面这些是信息面板用的
    var name = ""
    var stageName = ""
    var coatSummary = ""
    var companionText = ""
    var growthProgress = 0.0            // 0...1，离下一个成长阶段的进度
    var feedCount = 0
    var cabinetOpen = false
    var fullness = 0.0
    var energy = 0.0
    var mood = 0.0
    var bondLevel = 0
    var bondLine = ""
    var sexSymbol = ""
    var canAdopt = false
    var canRename = false
    var hydration = 0.0
    var foodLevel = 0.0             // 碗里还剩多少
    var waterLevel = 0.0            // 饮水机里还剩多少
    var sizePercent = 100
    var fish = 0                    // 小鱼干
    var nextToyPrice: Int?          // 下一个玩具要多少小鱼干（全解锁了就是 nil）
    var traitLine = ""              // "性格：贪吃、粘人 · 最爱：毛线球"
    var diaryLines: [String] = []   // 猫日记，最新的在前
    var departedLine: String?       // "在喵星：团子、年糕"
    var treatsMissing = 0           // 猫条架上还差几根才满
    var treatsCost = 0              // 补满要多少小鱼干
    var catCount = 1
    var hideInFullscreen = false
}

/// 菜单栏上的猫爪图标 + 下拉菜单
@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    private let statusItem: NSStatusItem
    private let titleItem = NSMenuItem()
    private let coatItem = NSMenuItem()
    private let companionItem = NSMenuItem()
    private let growthItem = NSMenuItem()
    private let fedItem = NSMenuItem()
    private let feedItem = NSMenuItem()
    private let treatsItem = NSMenuItem()
    private let shopItem = NSMenuItem()
    private let fishItem = NSMenuItem()
    private let departedItem = NSMenuItem()
    private let diaryItem = NSMenuItem()
    private let diaryMenu = NSMenu()
    private let redeemItem = NSMenuItem()
    private let tutorialItem = NSMenuItem()
    private let toggleItem = NSMenuItem()
    private let fullscreenItem = NSMenuItem()
    private let languageItem = NSMenuItem()
    private let languageMenu = NSMenu()
    private let quitItem = NSMenuItem()

    // 闭包回调：菜单本身不知道怎么喂猫，交给 AppDelegate 处理
    var infoProvider: (@MainActor () -> MenuInfo)?
    var onFeed: (@MainActor () -> Void)?
    var onRefillTreats: (@MainActor () -> Void)?    // 用小鱼干补满猫条
    var onShop: (@MainActor () -> Void)?            // 打开小鱼干商店
    var onRedeemPromo: (@MainActor () -> Void)?
    var onTutorial: (@MainActor () -> Void)?        // 再看一遍新手教程
    var onToggleHidden: (@MainActor () -> Void)?
    var onToggleFullscreen: (@MainActor () -> Void)?
    var onChangeLanguage: (@MainActor (AppLanguage) -> Void)?

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            if let image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "CatNest") {
                image.isTemplate = true          // 模板图：自动适配浅色/深色菜单栏
                button.image = image
            } else {
                button.title = "🐾"
            }
            button.toolTip = "CatNest"
        }

        menu.autoenablesItems = false
        for item in [titleItem, coatItem, companionItem, growthItem, fedItem, fishItem, departedItem] {
            item.isEnabled = false                // 只显示信息，不能点
            menu.addItem(item)
        }
        menu.addItem(.separator())

        feedItem.action = #selector(feedClicked)
        feedItem.image = NSImage(systemSymbolName: "fork.knife", accessibilityDescription: nil)
        feedItem.target = self
        menu.addItem(feedItem)

        shopItem.action = #selector(shopClicked)
        shopItem.image = NSImage(systemSymbolName: "cart", accessibilityDescription: nil)
        shopItem.target = self
        menu.addItem(shopItem)

        redeemItem.action = #selector(redeemClicked)
        redeemItem.image = NSImage(systemSymbolName: "gift", accessibilityDescription: nil)
        redeemItem.target = self
        menu.addItem(redeemItem)

        treatsItem.action = #selector(treatsClicked)
        treatsItem.image = NSImage(systemSymbolName: "fish", accessibilityDescription: nil)
        treatsItem.target = self
        menu.addItem(treatsItem)

        diaryItem.submenu = diaryMenu
        diaryItem.image = NSImage(systemSymbolName: "book", accessibilityDescription: nil)
        menu.addItem(diaryItem)

        toggleItem.action = #selector(toggleClicked)
        toggleItem.target = self
        menu.addItem(toggleItem)

        fullscreenItem.action = #selector(fullscreenClicked)
        fullscreenItem.target = self
        menu.addItem(fullscreenItem)

        menu.addItem(.separator())
        languageItem.submenu = languageMenu
        menu.addItem(languageItem)
        tutorialItem.action = #selector(tutorialClicked)
        tutorialItem.image = NSImage(systemSymbolName: "questionmark.circle", accessibilityDescription: nil)
        tutorialItem.target = self
        menu.addItem(tutorialItem)

        menu.addItem(.separator())
        quitItem.action = #selector(quitClicked)
        quitItem.keyEquivalent = "q"
        quitItem.target = self
        menu.addItem(quitItem)

        menu.delegate = self
        statusItem.menu = menu
    }

    /// 菜单每次打开前，系统都会调用这个方法 —— 在这里刷新陪伴时长
    func menuNeedsUpdate(_ menu: NSMenu) {
        refresh()
    }

    func refresh() {
        guard let info = infoProvider?() else { return }
        titleItem.attributedTitle = NSAttributedString(
            string: info.title,
            attributes: [.font: NSFont.boldSystemFont(ofSize: NSFont.systemFontSize)])
        coatItem.title = info.coatLine
        companionItem.title = info.companionLine
        growthItem.title = info.growthLine
        fedItem.title = info.fedLine
        fishItem.title = L10n.tr("Fish treats: \(info.fish)", "小鱼干：\(info.fish)", "小魚乾：\(info.fish)")
            + (info.nextToyPrice.map { L10n.tr(" (next toy: \($0))", "（下一个玩具要 \($0)）", "（下一個玩具要 \($0)）") } ?? "")
        departedItem.title = info.departedLine ?? ""
        shopItem.title = L10n.tr("Fish Shop…", "小鱼干商店…", "小魚乾商店…")
        if info.treatsMissing > 0 {
            let n = info.treatsMissing, c = info.treatsCost
            treatsItem.title = L10n.tr("Restock \(n) cat treat\(n == 1 ? "" : "s") (\(c) fish)",
                                       "用小鱼干补满猫条（\(n) 根，\(c) 条）",
                                       "用小魚乾補滿貓條（\(n) 根，\(c) 條）")
            treatsItem.isEnabled = info.fish >= c
        } else {
            treatsItem.title = L10n.tr("Cat treat shelf is full", "猫条架是满的", "貓條架是滿的")
            treatsItem.isEnabled = false
        }
        departedItem.isHidden = info.departedLine == nil
        diaryItem.title = L10n.tr("Cat Diary", "猫日记", "貓日記")
        diaryMenu.removeAllItems()
        let lines = info.diaryLines.isEmpty ? [L10n.tr("Nothing yet", "还没有什么事", "還沒有什麼事")] : info.diaryLines
        for line in lines {
            let item = NSMenuItem(title: line, action: nil, keyEquivalent: "")
            item.isEnabled = false
            diaryMenu.addItem(item)
        }
        feedItem.title = L10n.tr("Refill Food & Water", "加满猫粮和水", "加滿貓糧和水")
        toggleItem.title = info.isHidden
            ? L10n.tr("Show Cat", "显示猫咪", "顯示貓咪")
            : L10n.tr("Hide Cat", "隐藏猫咪", "隱藏貓咪")
        toggleItem.image = NSImage(systemSymbolName: info.isHidden ? "eye" : "eye.slash",
                                   accessibilityDescription: nil)
        fullscreenItem.title = L10n.tr("Hide in Fullscreen", "全屏时隐藏", "全螢幕時隱藏")
        fullscreenItem.state = info.hideInFullscreen ? .on : .off
        languageItem.title = L10n.tr("Language", "语言", "語言")
        redeemItem.title = L10n.tr("Redeem Code…", "兑换码…", "兌換碼…")
        tutorialItem.title = L10n.tr("Show Tutorial", "新手教程", "新手教學")
        rebuildLanguageMenu()
        quitItem.title = L10n.tr("Quit CatNest", "退出 CatNest", "退出 CatNest")
    }

    private func rebuildLanguageMenu() {
        languageMenu.removeAllItems()
        for lang in AppLanguage.allCases {
            let item = NSMenuItem(title: lang.menuTitle, action: #selector(languageSelected(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = lang.rawValue
            item.state = (L10n.override == lang) ? .on : .off
            languageMenu.addItem(item)
        }
    }

    /// 菜单栏图标在屏幕上的位置（教程的气泡要指着它）
    var iconFrame: CGRect? { statusItem.button?.window?.frame }

    @objc private func feedClicked() { onFeed?() }
    @objc private func treatsClicked() { onRefillTreats?() }
    @objc private func shopClicked() { onShop?() }
    @objc private func redeemClicked() { onRedeemPromo?() }
    @objc private func tutorialClicked() { onTutorial?() }
    @objc private func toggleClicked() { onToggleHidden?() }
    @objc private func fullscreenClicked() { onToggleFullscreen?() }
    @objc private func languageSelected(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let lang = AppLanguage(rawValue: raw) else { return }
        onChangeLanguage?(lang)
    }
    @objc private func quitClicked() { NSApp.terminate(nil) }
}

/// 把秒数变成"3 小时 12 分钟"或"3h 12m"这样的文字
enum Format {
    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let h = total / 3600, m = (total % 3600) / 60
        if h > 0 {
            return L10n.tr("\(h)h \(m)m", "\(h) 小时 \(m) 分钟", "\(h) 小時 \(m) 分鐘")
        }
        if m > 0 {
            return L10n.tr("\(m)m", "\(m) 分钟", "\(m) 分鐘")
        }
        return L10n.tr("< 1m", "不到 1 分钟", "不到 1 分鐘")
    }

    static func ago(_ date: Date) -> String {
        let s = max(0, Int(Date().timeIntervalSince(date)))
        if s < 60 { return L10n.tr("Just now", "刚刚", "剛剛") }
        if s < 3600 { return L10n.tr("\(s / 60)m ago", "\(s / 60) 分钟前", "\(s / 60) 分鐘前") }
        if s < 86400 { return L10n.tr("\(s / 3600)h ago", "\(s / 3600) 小时前", "\(s / 3600) 小時前") }
        return L10n.tr("\(s / 86400)d ago", "\(s / 86400) 天前", "\(s / 86400) 天前")
    }
}
