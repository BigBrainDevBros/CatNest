#if canImport(AppKit) && !WINSHIM
import AppKit

struct CollectionSnapshot {
    var fish: Int
    var unlockedBadges: Set<BadgeID>
    var unlockedAccessories: Set<Accessory>
    var unlockedThemes: Set<RoomTheme>
    var activeTheme: RoomTheme
    var unlockedToys: [ToyKind]
    var cats: [CatRecord]
    var departed: [DepartedCat]
    var dailyWishes: [WishKind]
    var completedWishes: Set<WishKind>
    var currentCatName: String
    var currentEmotion: String
    var equippedAccessory: Accessory?
}

@MainActor
final class CollectionPanelController: NSWindowController {
    var snapshotProvider: (@MainActor () -> CollectionSnapshot)?
    var onBuyAccessory: (@MainActor (Accessory) -> Void)?
    var onEquipAccessory: (@MainActor (Accessory?) -> Void)?
    var onBuyOrSelectTheme: (@MainActor (RoomTheme) -> Void)?
    var onSavePostcard: (@MainActor () -> Void)?

    private let tabs = NSTabView()
    private let badgesText = NSTextView()
    private let catpediaText = NSTextView()
    private let familyText = NSTextView()
    private let wishesText = NSTextView()
    private let accessoryPop = NSPopUpButton()
    private let themePop = NSPopUpButton()
    private let fishLabel = NSTextField(labelWithString: "")

    init() {
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 370),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        win.title = L10n.tr("CatNest Collection & Progress", "CatNest 图鉴与成长", "CatNest 圖鑑與成長")
        win.isReleasedWhenClosed = false
        win.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]     // 小屋开着时也能直接打开
        super.init(window: win)
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError("Unsupported") }

    func showPanel() {
        reload()
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    func reload() {
        guard let s = snapshotProvider?() else { return }
        fishLabel.stringValue = L10n.tr("Fish: \(s.fish)", "小鱼干：\(s.fish)", "小魚乾：\(s.fish)")

        // Milestones
        var badgeLines: [String] = []
        for b in BadgeID.allCases {
            let done = s.unlockedBadges.contains(b)
            let mark = done ? "[Unlocked]" : "[Locked]"
            badgeLines.append("\(mark) \(b.title) (+\(b.rewardFish) fish)")
        }
        badgesText.string = badgeLines.joined(separator: "\n")

        // Catpedia & Wardrobe
        var pedLines: [String] = []
        if s.currentCatName.isEmpty {                   // 家里还没有猫（开局选了狗、蛇、鱼缸）
            pedLines.append(L10n.tr("No cat at home yet. Strays may drop by!", "家里还没有猫，流浪猫偶尔会来串门哦", "家裡還沒有貓，流浪貓偶爾會來串門哦"))
        } else {
            pedLines.append(L10n.tr("Active Cat: \(s.currentCatName) · Mood: \(s.currentEmotion)", "当前猫咪：\(s.currentCatName) · 心情：\(s.currentEmotion)", "目前貓咪：\(s.currentCatName) · 心情：\(s.currentEmotion)"))
        }
        pedLines.append(L10n.tr("Unlocked Toys: \(s.unlockedToys.count)/\(ToyKind.allCases.count)", "已解锁玩具：\(s.unlockedToys.count)/\(ToyKind.allCases.count)", "已解鎖玩具：\(s.unlockedToys.count)/\(ToyKind.allCases.count)"))
        pedLines.append(L10n.tr("Unlocked Accessories: \(s.unlockedAccessories.filter { !$0.isLimited }.count)/\(Accessory.forSale.count)", "已解锁饰品：\(s.unlockedAccessories.filter { !$0.isLimited }.count)/\(Accessory.forSale.count)", "已解鎖飾品：\(s.unlockedAccessories.filter { !$0.isLimited }.count)/\(Accessory.forSale.count)"))
        pedLines.append("")
        pedLines.append(L10n.tr("Household Coats:", "家里毛色记录：", "家裡毛色記錄："))
        for c in s.cats {
            pedLines.append("- \(c.name) (\(c.sex.symbol)): \(c.coat.summary)")
        }
        catpediaText.string = pedLines.joined(separator: "\n")

        accessoryPop.removeAllItems()
        accessoryPop.addItem(withTitle: L10n.tr("No Accessory", "不佩戴饰品", "不佩戴飾品"))
        accessoryPop.lastItem?.representedObject = ""
        for acc in Accessory.allCases {
            let owned = s.unlockedAccessories.contains(acc)
            if acc.isLimited && !owned { continue }         // 限定的：没领到就不列出来
            let label = owned ? acc.displayName : "\(acc.displayName) (\(acc.price) fish)"
            accessoryPop.addItem(withTitle: label)
            accessoryPop.lastItem?.representedObject = acc.rawValue
            if s.equippedAccessory == acc { accessoryPop.select(accessoryPop.lastItem) }
        }

        themePop.removeAllItems()
        for theme in RoomTheme.allCases {
            let owned = theme.price == 0 || s.unlockedThemes.contains(theme)
            let label = owned ? theme.displayName : "\(theme.displayName) (\(theme.price) fish)"
            themePop.addItem(withTitle: label)
            themePop.lastItem?.representedObject = theme.rawValue
            if s.activeTheme == theme { themePop.select(themePop.lastItem) }
        }

        // Family Tree & Memorial
        var famLines: [String] = []
        famLines.append(L10n.tr("Current Household (\(s.cats.count)):", "当前家庭成员（\(s.cats.count)）：", "目前家庭成員（\(s.cats.count)）："))
        for c in s.cats {
            let parentStr = c.parents.map { $0.joined(separator: " & ") } ?? L10n.tr("Adopted", "领养", "領養")
            famLines.append("- \(c.name) \(c.sex.symbol) [\(parentStr)]")
        }
        if !s.departed.isEmpty {
            famLines.append("")
            famLines.append(L10n.tr("Planet Meow Memorial:", "喵星纪念册：", "喵星紀念冊："))
            for d in s.departed {
                famLines.append("- \(d.name) \(d.sex.symbol) (\(Int(d.hours.rounded()))h)")
            }
        }
        familyText.string = famLines.joined(separator: "\n")

        // Daily Wishes
        var wishLines: [String] = [L10n.tr("Gentle Daily Wishes (No Penalties):", "每日温柔心愿（无惩罚）：", "每日溫柔心願（無懲罰）："), ""]
        for w in s.dailyWishes {
            let done = s.completedWishes.contains(w)
            let mark = done ? "[Done]" : "[Open]"
            wishLines.append("\(mark) \(w.title) (+\(w.rewardFish) fish)")
        }
        wishesText.string = wishLines.joined(separator: "\n")
    }

    private func buildUI() {
        guard let content = window?.contentView else { return }

        fishLabel.frame = NSRect(x: 18, y: 334, width: 200, height: 20)
        fishLabel.font = NSFont.boldSystemFont(ofSize: 12)
        content.addSubview(fishLabel)

        let postcardBtn = NSButton(title: L10n.tr("Save Postcard PNG", "保存明信片 PNG", "儲存明信片 PNG"), target: self, action: #selector(postcardClicked))
        postcardBtn.frame = NSRect(x: 312, y: 330, width: 150, height: 26)
        content.addSubview(postcardBtn)

        tabs.frame = NSRect(x: 16, y: 16, width: 448, height: 306)
        tabs.autoresizingMask = [.width, .height]
        content.addSubview(tabs)

        tabs.addTabViewItem(makeScrollTab(label: L10n.tr("Milestones", "成就", "成就"), textView: badgesText))
        tabs.addTabViewItem(makeWardrobeTab())
        tabs.addTabViewItem(makeScrollTab(label: L10n.tr("Family Tree", "家族树", "家族樹"), textView: familyText))
        tabs.addTabViewItem(makeScrollTab(label: L10n.tr("Daily Wishes", "每日心愿", "每日心願"), textView: wishesText))
    }

    private func makeScrollTab(label: String, textView: NSTextView) -> NSTabViewItem {
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 420, height: 260))
        scroll.hasVerticalScroller = true
        textView.isEditable = false
        textView.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.frame = scroll.bounds
        scroll.documentView = textView
        let item = NSTabViewItem(identifier: label)
        item.label = label
        item.view = scroll
        return item
    }

    private func makeWardrobeTab() -> NSTabViewItem {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 420, height: 260))

        let accLbl = NSTextField(labelWithString: L10n.tr("Accessory:", "饰品：", "飾品："))
        accLbl.frame = NSRect(x: 12, y: 222, width: 90, height: 22)
        accessoryPop.frame = NSRect(x: 105, y: 218, width: 210, height: 26)
        let accBtn = NSButton(title: L10n.tr("Apply / Buy", "佩戴/购买", "佩戴/購買"), target: self, action: #selector(accessoryApplyClicked))
        accBtn.frame = NSRect(x: 322, y: 218, width: 96, height: 26)

        let thmLbl = NSTextField(labelWithString: L10n.tr("Theme:", "主题：", "主題："))
        thmLbl.frame = NSRect(x: 12, y: 186, width: 90, height: 22)
        themePop.frame = NSRect(x: 105, y: 182, width: 210, height: 26)
        let thmBtn = NSButton(title: L10n.tr("Apply / Buy", "切换/购买", "切換/購買"), target: self, action: #selector(themeApplyClicked))
        thmBtn.frame = NSRect(x: 322, y: 182, width: 96, height: 26)

        let scroll = NSScrollView(frame: NSRect(x: 12, y: 10, width: 406, height: 162))
        scroll.hasVerticalScroller = true
        catpediaText.isEditable = false
        catpediaText.font = NSFont.systemFont(ofSize: 12)
        catpediaText.frame = scroll.bounds
        scroll.documentView = catpediaText

        [accLbl, accessoryPop, accBtn, thmLbl, themePop, thmBtn, scroll].forEach { v.addSubview($0) }
        let item = NSTabViewItem(identifier: "catpedia")
        item.label = L10n.tr("Catpedia & Style", "图鉴与装扮", "圖鑑與裝扮")
        item.view = v
        return item
    }

    @objc private func accessoryApplyClicked() {
        guard let raw = accessoryPop.selectedItem?.representedObject as? String else { return }
        if raw.isEmpty {
            onEquipAccessory?(nil)
            reload()
            return
        }
        guard let acc = Accessory(rawValue: raw), let s = snapshotProvider?() else { return }
        if s.unlockedAccessories.contains(acc) {
            onEquipAccessory?(acc)
        } else {
            onBuyAccessory?(acc)
        }
        reload()
    }

    @objc private func themeApplyClicked() {
        guard let raw = themePop.selectedItem?.representedObject as? String, let theme = RoomTheme(rawValue: raw) else { return }
        onBuyOrSelectTheme?(theme)
        reload()
    }

    @objc private func postcardClicked() {
        onSavePostcard?()
    }
}
#endif
