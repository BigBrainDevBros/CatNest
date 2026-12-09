#if canImport(AppKit) && !WINSHIM
import AppKit


/// 菜单栏上的猫爪图标 + 下拉菜单
@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    private let statusItem: NSStatusItem
    private let updateItem = NSMenuItem()               // "更新到 0.6.4"：有新版本才出现
    private let updateSeparator = NSMenuItem.separator()
    private let titleItem = NSMenuItem()
    private let coatItem = NSMenuItem()
    private let companionItem = NSMenuItem()
    private let growthItem = NSMenuItem()
    private let fedItem = NSMenuItem()
    private let feedItem = NSMenuItem()
    private let treatsItem = NSMenuItem()
    private let shopItem = NSMenuItem()
    private let walkItem = NSMenuItem()
    private let fishItem = NSMenuItem()
    private let diaryItem = NSMenuItem()
    private let diaryMenu = NSMenu()
    private let redeemItem = NSMenuItem()
    private let tutorialItem = NSMenuItem()
    private let collectionItem = NSMenuItem()
    private let settingsItem = NSMenuItem()
    private let toggleItem = NSMenuItem()
    private let calmItem = NSMenuItem()
    private let ghostItem = NSMenuItem()
    private let focusItem = NSMenuItem()
    private let fullscreenItem = NSMenuItem()
    private let playItem = NSMenuItem()                 // "一起玩"子菜单（激光笔、集合、拍照……）
    private let playMenu = NSMenu()
    private var topItems: [NSMenuItem] = []             // 全屏小屋、选第一只宠物这些开关（每次刷新重建）
    private var playActions: [MenuAction] = []
    private var topActions: [MenuAction] = []
    private let languageItem = NSMenuItem()
    private let languageMenu = NSMenu()
    private let quitItem = NSMenuItem()

    // 闭包回调：菜单本身不知道怎么喂猫，交给 AppDelegate 处理
    var infoProvider: (@MainActor () -> MenuInfo)?
    var onFeed: (@MainActor () -> Void)?
    var onRefillTreats: (@MainActor () -> Void)?    // 用小鱼干补满猫条
    var onShop: (@MainActor () -> Void)?            // 打开小鱼干商店
    var onRedeemPromo: (@MainActor () -> Void)?
    var onWalkDog: (@MainActor () -> Void)?         // 带最想出门的那只狗去散步
    var onTutorial: (@MainActor () -> Void)?        // 再看一遍新手教程
    var onCollection: (@MainActor () -> Void)?
    var onSettings: (@MainActor () -> Void)?
    var onToggleHidden: (@MainActor () -> Void)?
    var onToggleCalm: (@MainActor () -> Void)?
    var onToggleGhost: (@MainActor () -> Void)?
    var onToggleFocus: (@MainActor () -> Void)?
    var onToggleFullscreen: (@MainActor () -> Void)?
    var onChangeLanguage: (@MainActor (AppLanguage) -> Void)?
    var onUpdate: (@MainActor () -> Void)?          // 一键更新到新版本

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
        updateItem.action = #selector(updateClicked)
        updateItem.image = NSImage(systemSymbolName: "arrow.down.circle.fill", accessibilityDescription: nil)
        updateItem.target = self
        updateItem.isHidden = true
        updateSeparator.isHidden = true
        menu.addItem(updateItem)
        menu.addItem(updateSeparator)
        for item in [titleItem, coatItem, companionItem, growthItem, fedItem, fishItem] {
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
        walkItem.action = #selector(walkClicked)
        walkItem.image = NSImage(systemSymbolName: "figure.walk", accessibilityDescription: nil)
        walkItem.target = self
        menu.addItem(walkItem)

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

        calmItem.action = #selector(calmClicked)
        calmItem.image = NSImage(systemSymbolName: "moon.zzz", accessibilityDescription: nil)
        calmItem.target = self
        menu.addItem(calmItem)

        ghostItem.action = #selector(ghostClicked)
        ghostItem.image = NSImage(systemSymbolName: "hand.raised.slash", accessibilityDescription: nil)
        ghostItem.target = self
        menu.addItem(ghostItem)

        focusItem.action = #selector(focusClicked)
        focusItem.image = NSImage(systemSymbolName: "timer", accessibilityDescription: nil)
        focusItem.target = self
        menu.addItem(focusItem)

        fullscreenItem.action = #selector(fullscreenClicked)
        fullscreenItem.target = self
        menu.addItem(fullscreenItem)

        playMenu.autoenablesItems = false           // 灰色的小提示要保持灰色
        playItem.submenu = playMenu
        playItem.image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil)
        menu.addItem(playItem)

        menu.addItem(.separator())
        languageItem.submenu = languageMenu
        menu.addItem(languageItem)
        tutorialItem.action = #selector(tutorialClicked)
        tutorialItem.image = NSImage(systemSymbolName: "questionmark.circle", accessibilityDescription: nil)
        tutorialItem.target = self
        menu.addItem(tutorialItem)

        collectionItem.action = #selector(collectionClicked)
        collectionItem.image = NSImage(systemSymbolName: "sparkles.rectangle.stack", accessibilityDescription: nil)
        collectionItem.target = self
        menu.addItem(collectionItem)

        settingsItem.action = #selector(settingsClicked)
        settingsItem.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        settingsItem.keyEquivalent = ","
        settingsItem.target = self
        menu.addItem(settingsItem)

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
        updateItem.isHidden = info.updateTitle == nil
        updateSeparator.isHidden = info.updateTitle == nil
        updateItem.title = info.updateTitle ?? ""
        updateItem.isEnabled = !info.updateBusy
        titleItem.attributedTitle = NSAttributedString(
            string: info.title,
            attributes: [.font: NSFont.boldSystemFont(ofSize: NSFont.systemFontSize)])
        coatItem.title = info.coatLine
        companionItem.title = info.companionLine
        growthItem.title = info.growthLine
        fedItem.title = info.fedLine
        // 没有猫的时候：空着的那几行不显示，猫条也不显示
        coatItem.isHidden = info.coatLine.isEmpty
        growthItem.isHidden = info.growthLine.isEmpty
        fedItem.isHidden = info.fedLine.isEmpty
        treatsItem.isHidden = info.isHousehold
        fishItem.title = L10n.tr("Fish treats: \(info.fish)", "小鱼干：\(info.fish)", "小魚乾：\(info.fish)")
            + (info.nextToyPrice.map { L10n.tr(" (next toy: \($0))", "（下一个玩具要 \($0)）", "（下一個玩具要 \($0)）") } ?? "")
        shopItem.title = L10n.tr("Fish Shop…", "小鱼干商店…", "小魚乾商店…")
        walkItem.title = info.walkDogTitle ?? ""
        walkItem.isHidden = info.walkDogTitle == nil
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
        diaryItem.title = info.isHousehold ? L10n.tr("Pet Diary", "宠物日记", "寵物日記") : L10n.tr("Cat Diary", "猫日记", "貓日記")
        diaryMenu.removeAllItems()
        let lines = info.diaryLines.isEmpty ? [L10n.tr("Nothing yet", "还没有什么事", "還沒有什麼事")] : info.diaryLines
        for line in lines {
            let item = NSMenuItem(title: line, action: nil, keyEquivalent: "")
            item.isEnabled = false
            diaryMenu.addItem(item)
        }
        feedItem.title = L10n.tr("Refill Food & Water", "加满猫粮和水", "加滿貓糧和水")
        if info.isHousehold {
            toggleItem.title = info.isHidden ? L10n.tr("Show Pets", "显示宠物", "顯示寵物") : L10n.tr("Hide Pets", "隐藏宠物", "隱藏寵物")
        } else {
            toggleItem.title = info.isHidden ? L10n.tr("Show Cat", "显示猫咪", "顯示貓咪") : L10n.tr("Hide Cat", "隐藏猫咪", "隱藏貓咪")
        }
        toggleItem.image = NSImage(systemSymbolName: info.isHidden ? "eye" : "eye.slash",
                                   accessibilityDescription: nil)
        fullscreenItem.title = L10n.tr("Hide in Fullscreen", "全屏时隐藏", "全螢幕時隱藏")
        fullscreenItem.state = info.hideInFullscreen ? .on : .off
        calmItem.title = info.workflowLabel.map {
            L10n.tr("Calm Mode (\($0))", "安静模式（\($0)）", "安靜模式（\($0)）")
        } ?? L10n.tr("Calm Mode", "安静模式", "安靜模式")
        calmItem.state = info.calmMode ? .on : .off
        ghostItem.title = L10n.tr("Ghost Mode (Click-Through)", "穿透模式（不挡点击）", "穿透模式（不擋點擊）")
        ghostItem.state = info.ghostMode ? .on : .off
        if let rem = info.focusRemainingLabel {
            focusItem.title = L10n.tr("Stop Focus (\(rem) left)", "停止专注（剩余 \(rem)）", "停止專注（剩餘 \(rem)）")
            focusItem.state = .on
        } else {
            focusItem.title = L10n.tr("Start 25m Focus Session", "开始 25 分钟专注", "開始 25 分鐘專注")
            focusItem.state = .off
        }
        languageItem.title = L10n.tr("Language", "语言", "語言")
        redeemItem.title = L10n.tr("Redeem Code…", "兑换码…", "兌換碼…")
        tutorialItem.title = L10n.tr("Show Tutorial", "新手教程", "新手教學")
        collectionItem.title = L10n.tr("Collection & Family Tree…", "图鉴与家族树…", "圖鑑與家族樹…")
        settingsItem.title = L10n.tr("Settings…", "设置…", "設定…")
        rebuildLanguageMenu()
        rebuildActions(info)
        quitItem.title = L10n.tr("Quit CatNest", "退出 CatNest", "退出 CatNest")
    }

    /// "一起玩"子菜单和那几个开关：内容由 AppDelegate 给（MenuAction），这里只负责摆出来
    private func rebuildActions(_ info: MenuInfo) {
        playActions = info.playActions
        playItem.title = L10n.tr("Play Together", "一起玩", "一起玩")
        playItem.isHidden = playActions.isEmpty
        playMenu.removeAllItems()
        for (i, a) in playActions.enumerated() {
            let item = NSMenuItem(title: a.title, action: #selector(playClicked(_:)), keyEquivalent: "")
            item.target = self
            item.tag = i
            item.state = a.checked ? .on : .off
            item.isEnabled = a.enabled
            if let sym = a.symbol { item.image = NSImage(systemSymbolName: sym, accessibilityDescription: nil) }
            playMenu.addItem(item)
        }
        topActions = info.topActions
        topItems.forEach { menu.removeItem($0) }
        topItems.removeAll()
        guard var at = menu.items.firstIndex(of: playItem) else { return }
        for (i, a) in topActions.enumerated() {
            let item = NSMenuItem(title: a.title, action: #selector(topClicked(_:)), keyEquivalent: "")
            item.target = self
            item.tag = i
            item.state = a.checked ? .on : .off
            item.isEnabled = a.enabled
            if let sym = a.symbol { item.image = NSImage(systemSymbolName: sym, accessibilityDescription: nil) }
            menu.insertItem(item, at: at)
            at += 1
            topItems.append(item)
        }
    }

    @objc private func playClicked(_ sender: NSMenuItem) {
        guard playActions.indices.contains(sender.tag) else { return }
        playActions[sender.tag].run()
    }

    @objc private func topClicked(_ sender: NSMenuItem) {
        guard topActions.indices.contains(sender.tag) else { return }
        topActions[sender.tag].run()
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
    @objc private func walkClicked() { onWalkDog?() }
    @objc private func tutorialClicked() { onTutorial?() }
    @objc private func collectionClicked() { onCollection?() }
    @objc private func settingsClicked() { onSettings?() }
    @objc private func toggleClicked() { onToggleHidden?() }
    @objc private func calmClicked() { onToggleCalm?() }
    @objc private func ghostClicked() { onToggleGhost?() }
    @objc private func focusClicked() { onToggleFocus?() }
    @objc private func updateClicked() { onUpdate?() }
    @objc private func fullscreenClicked() { onToggleFullscreen?() }
    @objc private func languageSelected(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let lang = AppLanguage(rawValue: raw) else { return }
        onChangeLanguage?(lang)
    }
    @objc private func quitClicked() { NSApp.terminate(nil) }
}
#endif
