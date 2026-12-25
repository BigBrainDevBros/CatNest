// Sources/CatNest/collectionpanel.swift — Collectionpanel implementation.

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
    var dogs: [DogRecord] = []
    var snakes: [SnakeRecord] = []
    var tigers: [TigerRecord] = []
    var critters: [CritterRecord] = []
    var aquariumCount: Int = 0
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
    private let postcardBtn = NSButton(title: "", target: nil, action: nil)

    init() {
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 490, height: 380),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        win.title = L10n.tr("CatNest Collection & Progress", "CatNest 图鉴与成长", "CatNest 圖鑑與成長")
        win.isReleasedWhenClosed = false
        win.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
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

    private func styledText(_ build: (NSMutableAttributedString) -> Void) -> NSAttributedString {
        let result = NSMutableAttributedString()
        build(result)
        return result
    }

    private func appendHeader(_ out: NSMutableAttributedString, _ text: String) {
        if out.length > 0 { out.append(NSAttributedString(string: "\n")) }
        out.append(NSAttributedString(string: "\(text)\n", attributes: [
            .font: NSFont.boldSystemFont(ofSize: 13),
            .foregroundColor: NSColor.labelColor
        ]))
    }

    private func appendRow(_ out: NSMutableAttributedString, _ text: String, muted: Bool = false) {
        out.append(NSAttributedString(string: "\(text)\n", attributes: [
            .font: NSFont.systemFont(ofSize: 12),
            .foregroundColor: muted ? NSColor.secondaryLabelColor : NSColor.labelColor
        ]))
    }

    func reload() {
        guard let s = snapshotProvider?() else { return }
        fishLabel.stringValue = L10n.tr("Fish: \(s.fish)", "小鱼干：\(s.fish)", "小魚乾：\(s.fish)")
        postcardBtn.isEnabled = !s.currentCatName.isEmpty

        let unlockedCount = s.unlockedBadges.count
        badgesText.textStorage?.setAttributedString(styledText { out in
            appendHeader(out, L10n.tr("Milestones (\(unlockedCount)/\(BadgeID.allCases.count))",
                                      "成就进度（\(unlockedCount)/\(BadgeID.allCases.count)）",
                                      "成就進度（\(unlockedCount)/\(BadgeID.allCases.count)）"))
            for b in BadgeID.allCases {
                let done = s.unlockedBadges.contains(b)
                let mark = done ? "✓" : "○"
                appendRow(out, "  \(mark) \(b.title)  (+\(b.rewardFish))", muted: !done)
            }
        })

        let totalPets = s.cats.count + s.dogs.count + s.snakes.count + s.tigers.count + s.critters.count + s.aquariumCount
        catpediaText.textStorage?.setAttributedString(styledText { out in
            if s.currentCatName.isEmpty {
                appendHeader(out, L10n.tr("Household Overview (\(totalPets) companions)",
                                          "家庭概览（共 \(totalPets) 位伙伴）",
                                          "家庭概覽（共 \(totalPets) 位夥伴）"))
            } else {
                appendHeader(out, L10n.tr("Active Cat: \(s.currentCatName) · \(s.currentEmotion)",
                                          "当前猫咪：\(s.currentCatName) · \(s.currentEmotion)",
                                          "目前貓咪：\(s.currentCatName) · \(s.currentEmotion)"))
            }
            appendRow(out, L10n.tr("  Toys unlocked: \(s.unlockedToys.count)/\(ToyKind.allCases.count)",
                                   "  已解锁玩具：\(s.unlockedToys.count)/\(ToyKind.allCases.count)",
                                   "  已解鎖玩具：\(s.unlockedToys.count)/\(ToyKind.allCases.count)"))
            appendRow(out, L10n.tr("  Accessories unlocked: \(s.unlockedAccessories.filter { !$0.isLimited }.count)/\(Accessory.forSale.count)",
                                   "  已解锁饰品：\(s.unlockedAccessories.filter { !$0.isLimited }.count)/\(Accessory.forSale.count)",
                                   "  已解鎖飾品：\(s.unlockedAccessories.filter { !$0.isLimited }.count)/\(Accessory.forSale.count)"))
            appendRow(out, L10n.tr("  Themes unlocked: \(s.unlockedThemes.count + 1)/\(RoomTheme.allCases.count)",
                                   "  已解锁主题：\(s.unlockedThemes.count + 1)/\(RoomTheme.allCases.count)",
                                   "  已解鎖主題：\(s.unlockedThemes.count + 1)/\(RoomTheme.allCases.count)"))
            if !s.cats.isEmpty {
                appendHeader(out, L10n.tr("Cat Coats", "猫咪毛色", "貓咪毛色"))
                for c in s.cats {
                    appendRow(out, "  • \(c.name) (\(c.sex.symbol)): \(c.coat.summary)")
                }
            }
        })

        accessoryPop.removeAllItems()
        accessoryPop.addItem(withTitle: L10n.tr("No Accessory", "不佩戴饰品", "不佩戴飾品"))
        accessoryPop.lastItem?.representedObject = ""
        for acc in Accessory.allCases {
            let owned = s.unlockedAccessories.contains(acc)
            if acc.isLimited && !owned { continue }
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

        familyText.textStorage?.setAttributedString(styledText { out in
            appendHeader(out, L10n.tr("Household (\(totalPets))", "家庭成员（\(totalPets)）", "家庭成員（\(totalPets)）"))
            if !s.cats.isEmpty {
                for c in s.cats {
                    let parentStr = c.parents.map { $0.joined(separator: " & ") } ?? L10n.tr("Adopted", "领养", "領養")
                    appendRow(out, "  • \(c.name) \(c.sex.symbol) — \(parentStr)")
                }
            }
            for d in s.dogs {
                appendRow(out, "  • \(d.name) (\(L10n.tr("Dog", "小狗", "小狗")))")
            }
            for sn in s.snakes {
                appendRow(out, "  • \(sn.name) (\(L10n.tr("Snake", "小蛇", "小蛇")))")
            }
            for t in s.tigers {
                appendRow(out, "  • \(t.name) (\(L10n.tr("Tiger", "小老虎", "小老虎")))")
            }
            for cr in s.critters {
                let kindLabel = cr.kind == .bird ? L10n.tr("Bird", "小鸟", "小鳥") : L10n.tr("Hamster", "仓鼠", "倉鼠")
                appendRow(out, "  • \(cr.name) (\(kindLabel))")
            }
            if s.aquariumCount > 0 {
                appendRow(out, "  • " + L10n.tr("Aquarium (\(s.aquariumCount) creatures)",
                                                "鱼缸（\(s.aquariumCount) 只水生伙伴）",
                                                "魚缸（\(s.aquariumCount) 隻水生夥伴）"))
            }
            if totalPets == 0 {
                appendRow(out, L10n.tr("  No companions adopted yet.", "  还没有领养宠物。", "  還沒有領養寵物。"), muted: true)
            }
            if !s.departed.isEmpty {
                appendHeader(out, L10n.tr("Memorial", "纪念册", "紀念冊"))
                for d in s.departed {
                    appendRow(out, "  • \(d.name) \(d.sex.symbol) (\(Int(d.hours.rounded()))h)", muted: true)
                }
            }
        })

        let doneWishes = s.dailyWishes.filter { s.completedWishes.contains($0) }.count
        wishesText.textStorage?.setAttributedString(styledText { out in
            appendHeader(out, L10n.tr("Daily Wishes (\(doneWishes)/\(s.dailyWishes.count)) · No Penalties",
                                      "每日温柔心愿（\(doneWishes)/\(s.dailyWishes.count)）· 无惩罚",
                                      "每日溫柔心願（\(doneWishes)/\(s.dailyWishes.count)）· 無懲罰"))
            for w in s.dailyWishes {
                let done = s.completedWishes.contains(w)
                let mark = done ? "✓" : "○"
                appendRow(out, "  \(mark) \(w.title)  (+\(w.rewardFish))", muted: !done)
            }
        })
    }

    private func buildUI() {
        guard let content = window?.contentView else { return }

        fishLabel.frame = NSRect(x: 18, y: 344, width: 220, height: 20)
        fishLabel.font = NSFont.boldSystemFont(ofSize: 12)
        content.addSubview(fishLabel)

        postcardBtn.title = L10n.tr("Save Postcard PNG", "保存明信片 PNG", "儲存明信片 PNG")
        postcardBtn.target = self
        postcardBtn.action = #selector(postcardClicked)
        postcardBtn.frame = NSRect(x: 320, y: 340, width: 152, height: 26)
        content.addSubview(postcardBtn)

        tabs.frame = NSRect(x: 16, y: 16, width: 458, height: 316)
        tabs.autoresizingMask = [.width, .height]
        content.addSubview(tabs)

        tabs.addTabViewItem(makeScrollTab(label: L10n.tr("Household", "家庭成员", "家庭成員"), textView: familyText))
        tabs.addTabViewItem(makeWardrobeTab())
        tabs.addTabViewItem(makeScrollTab(label: L10n.tr("Daily Wishes", "每日心愿", "每日心願"), textView: wishesText))
        tabs.addTabViewItem(makeScrollTab(label: L10n.tr("Milestones", "成就", "成就"), textView: badgesText))
    }

    private func makeScrollTab(label: String, textView: NSTextView) -> NSTabViewItem {
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 430, height: 270))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        textView.isEditable = false
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.frame = scroll.bounds
        scroll.documentView = textView
        let item = NSTabViewItem(identifier: label)
        item.label = label
        item.view = scroll
        return item
    }

    private func makeWardrobeTab() -> NSTabViewItem {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 430, height: 270))

        let accLbl = NSTextField(labelWithString: L10n.tr("Accessory:", "饰品：", "飾品："))
        accLbl.frame = NSRect(x: 12, y: 230, width: 90, height: 22)
        accessoryPop.frame = NSRect(x: 105, y: 226, width: 215, height: 26)
        let accBtn = NSButton(title: L10n.tr("Apply / Buy", "佩戴/购买", "佩戴/購買"), target: self, action: #selector(accessoryApplyClicked))
        accBtn.frame = NSRect(x: 326, y: 226, width: 96, height: 26)

        let thmLbl = NSTextField(labelWithString: L10n.tr("Theme:", "主题：", "主題："))
        thmLbl.frame = NSRect(x: 12, y: 194, width: 90, height: 22)
        themePop.frame = NSRect(x: 105, y: 190, width: 215, height: 26)
        let thmBtn = NSButton(title: L10n.tr("Apply / Buy", "切换/购买", "切換/購買"), target: self, action: #selector(themeApplyClicked))
        thmBtn.frame = NSRect(x: 326, y: 190, width: 96, height: 26)

        let scroll = NSScrollView(frame: NSRect(x: 12, y: 10, width: 410, height: 170))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        catpediaText.isEditable = false
        catpediaText.textContainerInset = NSSize(width: 8, height: 8)
        catpediaText.frame = scroll.bounds
        scroll.documentView = catpediaText

        [accLbl, accessoryPop, accBtn, thmLbl, themePop, thmBtn, scroll].forEach { v.addSubview($0) }
        let item = NSTabViewItem(identifier: "catpedia")
        item.label = L10n.tr("Style & Overview", "装扮与概览", "裝扮與概覽")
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
