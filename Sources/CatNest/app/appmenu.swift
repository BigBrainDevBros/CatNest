#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#endif

/// 菜单栏（Mac）和托盘（Windows）的整个菜单。常用的放在最外面，其他的按用途收进子菜单：
///
///   名字、小鱼干
///   加满粮水 / 商店 / 整理模式 / 全部显示（有单独藏起来的才出现）
///   照顾和玩耍 ▸  房间和游乐场 ▸  学习 ▸  显示 ▸  日记和图鉴 ▸
///   兑换码 / 设置 / 帮助 ▸
///   退出
extension AppDelegate {
    func menuTree() -> [MenuAction] {
        let info = menuInfo(for: panelCat)
        var list: [MenuAction] = []
        if let update = info.updateTitle {
            list.append(MenuAction(title: update, enabled: !info.updateBusy, symbol: "arrow.down.circle.fill") { [unowned self] in
                self.installUpdate()
            })
            list.append(.separator)
        }
        list.append(statusMenu(info))
        list.append(.note(L10n.tr("Fish treats: \(info.fish)", "小鱼干：\(info.fish)", "小魚乾：\(info.fish)")
            + (info.nextToyPrice.map { L10n.tr(" (next toy: \($0))", "（下一个玩具要 \($0)）", "（下一個玩具要 \($0)）") } ?? "")))
        list.append(.separator)
        if let starter = starterMenuAction() { list += [starter, .separator] }

        list.append(MenuAction(title: refillTitle(info), symbol: "fork.knife") { [unowned self] in
            self.room.refill(self.room.bowl)
            self.room.refill(self.room.fountain)
        })
        list.append(MenuAction(title: L10n.tr("Fish Shop…", "小鱼干商店…", "小魚乾商店…"), symbol: "cart") { [unowned self] in
            self.openShop(near: nil)
        })
        if !awaitingStarter { list.append(tidyModeMenuAction()) }
        if let all = showAllMenuAction() { list.append(all) }
        list.append(.separator)

        let care = careMenu(info)
        if !care.isEmpty { list.append(.group(L10n.tr("Care & Play", "照顾和玩耍", "照顧和玩耍"), "heart", care)) }
        if !awaitingStarter {
            list.append(.group(L10n.tr("Rooms & Playgrounds", "房间和游乐场", "房間和遊樂場"), "house", roomMenu()))
            list.append(.group(studyMenuTitle, "timer", studyMenuActions()))
        }
        list.append(.group(L10n.tr("Display", "显示", "顯示"), "eye", displayMenu(info)))
        list.append(.group(L10n.tr("Diary & Collection", "日记和图鉴", "日記和圖鑑"), "book", diaryMenu(info)))
        list.append(.separator)

        list.append(MenuAction(title: L10n.tr("Redeem Code…", "兑换码…", "兌換碼…"), symbol: "gift") { [unowned self] in
            self.redeemPromoCode()
        })
        #if canImport(AppKit) && !WINSHIM
        list.append(MenuAction(title: L10n.tr("Settings…", "设置…", "設定…"), symbol: "gearshape", key: ",") { [unowned self] in
            self.openSettings()
        })
        #endif
        list.append(.group(L10n.tr("Help & Language", "帮助和语言", "說明和語言"), "questionmark.circle", helpMenu()))
        list.append(.separator)
        list.append(MenuAction(title: L10n.tr("Quit CatNest", "退出 CatNest", "退出 CatNest"), symbol: "power", key: "q") {
            NSApp.terminate(nil)
        })
        return list
    }

    /// 第一行：名字。详细的几行（毛色、陪伴时长、成长、上次吃饭）收在它的子菜单里
    private func statusMenu(_ info: MenuInfo) -> MenuAction {
        let lines = [info.coatLine, info.companionLine, info.growthLine, info.fedLine].filter { !$0.isEmpty }
        return MenuAction(title: info.title, symbol: "pawprint", bold: true, children: lines.map { .note($0) })
    }

    /// "加满猫粮和水（粮 75%，水 50%）"
    private func refillTitle(_ info: MenuInfo) -> String {
        let f = Int((info.foodLevel * 100).rounded()), w = Int((info.waterLevel * 100).rounded())
        return L10n.tr("Refill Food & Water (\(f)%, \(w)%)", "加满猫粮和水（粮 \(f)%，水 \(w)%）", "加滿貓糧和水（糧 \(f)%，水 \(w)%）")
    }

    /// 领养新猫、开关玩具柜
    private func homeCareActions() -> [MenuAction] {
        let open = room.isCabinetOpen, canAdopt = records.count < 2 && hasRoom(forCat: true)
        return [
            MenuAction(title: canAdopt ? L10n.tr("Adopt a Cat", "领养新猫", "領養新貓") : L10n.tr("No Room for Another Cat", "家里住不下新猫了", "家裡住不下新貓了"),
                       enabled: canAdopt, symbol: "plus.circle") { [unowned self] in self.adopt() },
            MenuAction(title: open ? L10n.tr("Close Toy Cabinet", "关上玩具柜", "關上玩具櫃") : L10n.tr("Open Toy Cabinet", "打开玩具柜", "打開玩具櫃"),
                       symbol: "archivebox") { [unowned self] in self.room.toggleCabinet() },
        ]
    }

    /// 所有东西的大小：选一档，确认后重启
    private func sizeMenu() -> [MenuAction] {
        let steps = CatCanvas.sizeSteps, now = steps.firstIndex(of: CatCanvas.pixelSize) ?? 3
        return steps.indices.map { i in
            MenuAction(title: "\(Int((steps[i] / 3 * 100).rounded()))%", checked: i == now) { [unowned self] in self.changeScale(by: i - now) }
        }
    }

    /// 照顾和玩耍：领养、玩具柜、猫条、遛狗、保姆、激光笔、集合……
    private func careMenu(_ info: MenuInfo) -> [MenuAction] {
        var list: [MenuAction] = awaitingStarter ? [] : homeCareActions()
        if !info.isHousehold {
            if info.treatsMissing > 0 {
                let n = info.treatsMissing, c = info.treatsCost
                list.append(MenuAction(title: L10n.tr("Restock \(n) cat treat\(n == 1 ? "" : "s") (\(c) fish)",
                                                      "用小鱼干补满猫条（\(n) 根，\(c) 条）",
                                                      "用小魚乾補滿貓條（\(n) 根，\(c) 條）"),
                                       enabled: info.fish >= c, symbol: "fish") { [unowned self] in self.refillTreats() })
            } else {
                list.append(MenuAction(title: L10n.tr("Cat treat shelf is full", "猫条架是满的", "貓條架是滿的"),
                                       enabled: false, symbol: "fish"))
            }
        }
        if let walk = info.walkDogTitle {
            list.append(MenuAction(title: walk, symbol: "figure.walk") { [unowned self] in
                if let dog = self.dogMostWantingWalk { self.startWalk(dog) }
            })
        }
        if let sitter = sitterMenuAction() { list.append(sitter) }
        let play = playMenuActions()
        if !list.isEmpty && !play.isEmpty { list.append(.separator) }
        return list + play
    }

    private func roomMenu() -> [MenuAction] {
        [roomMenuAction(), playgroundMenuAction()].compactMap { $0 } + [
            .separator,
            .group(L10n.tr("Theme", "主题", "主題"), "paintpalette", themeMenu()),
            .group(L10n.tr("Room Decorations", "小屋装饰", "小屋裝飾"), "sparkles", decorMenu()),
        ]
    }

    /// 学习那一组的标题：正在学的时候直接写剩多久
    private var studyMenuTitle: String {
        guard study.on, study.timer.phase != .ready else { return L10n.tr("Study", "学习", "學習") }
        let left = study.timer.remainingLabel(at: Date())
        return study.timer.phase == .rest ? L10n.tr("Study (break, \(left))", "学习（休息，剩 \(left)）", "學習（休息，剩 \(left)）")
                                          : L10n.tr("Study (\(left) left)", "学习（剩 \(left)）", "學習（剩 \(left)）")
    }

    private func displayMenu(_ info: MenuInfo) -> [MenuAction] {
        let toggle: String
        if info.isHousehold {
            toggle = info.isHidden ? L10n.tr("Show Pets", "显示宠物", "顯示寵物") : L10n.tr("Hide Pets", "隐藏宠物", "隱藏寵物")
        } else {
            toggle = info.isHidden ? L10n.tr("Show Cat", "显示猫咪", "顯示貓咪") : L10n.tr("Hide Cat", "隐藏猫咪", "隱藏貓咪")
        }
        let suit = ownsSantaSuit && !records.isEmpty
            ? [MenuAction(title: Accessory.santaSuit.displayName, checked: allWearSantaSuit, symbol: "gift") { [unowned self] in self.toggleSantaSuit() }] : []
        return suit + [
            MenuAction(title: toggle, symbol: info.isHidden ? "eye" : "eye.slash") { [unowned self] in
                self.setUserHidden(!self.save.userHidden)
            },
            MenuAction(title: L10n.tr("Hide in Fullscreen", "全屏时隐藏", "全螢幕時隱藏"), checked: info.hideInFullscreen,
                       symbol: "arrow.up.left.and.arrow.down.right") { [unowned self] in self.toggleHideInFullscreen() },
            .group(L10n.tr("Size (\(info.sizePercent)%)", "大小（\(info.sizePercent)%）", "大小（\(info.sizePercent)%）"), "textformat.size", sizeMenu()),
            .separator,
            MenuAction(title: info.workflowLabel.map { L10n.tr("Calm Mode (\($0))", "安静模式（\($0)）", "安靜模式（\($0)）") }
                           ?? L10n.tr("Calm Mode", "安静模式", "安靜模式"),
                       checked: info.calmMode, symbol: "moon.zzz") { [unowned self] in self.toggleManualCalm() },
            MenuAction(title: L10n.tr("Pet Calls", "宠物叫声", "寵物叫聲"), checked: petCallsOn, symbol: "speaker.wave.2") { [unowned self] in self.togglePetCalls() },
            MenuAction(title: L10n.tr("Ghost Mode (Click-Through)", "穿透模式（不挡点击）", "穿透模式（不擋點擊）"),
                       checked: info.ghostMode, symbol: "hand.raised.slash") { [unowned self] in self.toggleGhostMode() },
        ]
    }

    private func diaryMenu(_ info: MenuInfo) -> [MenuAction] {
        var list: [MenuAction] = []
        #if canImport(AppKit) && !WINSHIM
        list.append(MenuAction(title: L10n.tr("Collection & Family Tree…", "图鉴与家族树…", "圖鑑與家族樹…"),
                               symbol: "sparkles.rectangle.stack") { [unowned self] in self.openCollection() })
        list.append(.separator)
        #endif
        let lines = info.diaryLines.isEmpty ? [L10n.tr("Nothing yet", "还没有什么事", "還沒有什麼事")] : info.diaryLines
        return list + lines.map { .note($0) }
    }

    private func helpMenu() -> [MenuAction] {
        [
            MenuAction(title: L10n.tr("Show Tutorial", "新手教程", "新手教學"), symbol: "questionmark.circle") { [unowned self] in
                self.startTutorial()
            },
            .group(L10n.tr("Language", "语言", "語言"), "globe", AppLanguage.allCases.map { lang in
                MenuAction(title: lang.menuTitle, checked: L10n.override == lang, symbol: "character") { [unowned self] in
                    self.setLanguage(lang)
                }
            }),
            .separator,
            MenuAction(title: L10n.tr("Creators", "创作者", "創作者"), symbol: "person.2") { [unowned self] in self.showCreators() },
        ]
    }

    /// 创作者
    func showCreators() {
        notify(title: L10n.tr("CatNest Creators", "CatNest 创作者", "CatNest 創作者"),
               message: Creators.line + "\n\n" + L10n.tr("Thank you for giving these little ones a home.",
                                                         "谢谢你给这些小家伙一个家。", "謝謝你給這些小傢伙一個家。"))
    }
}

/// CatNest 是谁做的
enum Creators {
    static let names = ["Luffy", "Even"]
    static var line: String { names.joined(separator: L10n.tr(" & ", " 和 ", " 和 ")) }
}
