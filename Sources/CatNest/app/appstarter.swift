#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 开局选第一只动物，以及"家里一只猫都没有"时菜单和面板该显示什么。
/// - 全新存档：先弹选择面板（StarterPicker.swift），选好了才把那只动物放到桌面上、开始教程
/// - 老存档：从来不弹（save.cats 有东西，或者 save.starter 已经有值）
/// - 选了狗、蛇、鱼缸：家里没有猫。流浪猫照样会来，收养一只就有猫了
extension AppDelegate {

    // MARK: - 选择面板

    func showStarterPicker() {
        guard awaitingStarter else { return }
        if let picker = starterPicker {
            picker.show()                               // 已经开着（或者被挡住了）：再摆到正中间
            return
        }
        // 先把四种都"摇"好：卡片上看到的名字和样子，就是领回家的那一只
        let roll = starterRoll ?? Self.rollStarter()
        starterRoll = roll
        let picker = StarterPickerController(roll: roll, base: room.art.palette)
        picker.onChoose = { [unowned self] pet in self.chooseStarter(pet) }
        starterPicker = picker
        picker.show()
        Log.debug("弹出开局选择面板")
    }

    /// 给四种动物各起一个名字（互相不重复）
    static func rollStarter() -> StarterRoll {
        var used: Set<String> = []
        return StarterRoll.random {
            let name = SaveData.localizedNames.filter { !used.contains($0) }.randomElement() ?? "Mochi"
            used.insert(name)
            return name
        }
    }

    /// 选好了：写进存档、放到桌面上、存档、开始教程
    func chooseStarter(_ pet: StarterPet) {
        guard awaitingStarter, let roll = starterRoll else { return }
        StarterSetup.apply(pet, roll: roll, to: &save, clock: clock.total)
        awaitingStarter = false
        starterPicker?.close()
        starterPicker = nil
        if !options.debugStarter { store.isScratch = false }   // 从现在起正常存档（--debug-starter 永远不写）
        switch pet {
        case .cat:
            records = save.cats ?? []
            for i in records.indices { fillPersonality(&records[i]) }
            for r in records { loop.add(makeCat(r)) }
        case .dog:
            for r in save.dogs ?? [] where !dogRecords.contains(where: { $0.id == r.id }) {
                dogRecords.append(r)
                room.dogs.append(makeDog(r))
            }
        case .snake, .aquarium, .tiger:
            break                                       // 蛇和鱼缸：存档里写好了，由它们自己的代码摆出来
        }
        starterChosenHooks.forEach { $0(pet) }
        loop.hiddenByUser = save.userHidden
        let name = roll.petName(pet)
        writeDiary(pet == .aquarium
                   ? L10n.tr("Set up a fish tank for \(name)", "摆好了鱼缸，住进了\(name)", "擺好了魚缸，住進了\(name)")
                   : L10n.tr("\(name) moved in. Welcome home!", "\(name)搬进来啦，欢迎回家！", "\(name)搬進來啦，歡迎回家！"))
        Log.debug("开局选了：\(pet.rawValue)（\(name)）")
        statusBar.refresh()
        persist()
        room.requestFrame()
        if save.tutorialDone != true || options.debugTutorial {
            after(2.5) { [unowned self] in self.startTutorial() }
        }
    }

    /// 菜单里的"选第一只动物…"（面板被挡住、或者不小心藏起来了，可以从这里再叫出来）
    func starterMenuAction() -> MenuAction? {
        guard awaitingStarter else { return nil }
        return MenuAction(title: L10n.tr("Choose Your First Pet…", "选第一只宠物…", "選第一隻寵物…"), symbol: "pawprint") { [unowned self] in
            self.showStarterPicker()
        }
    }

    // MARK: - 一只猫都没有的时候

    /// 你家自己的猫（不算来串门的流浪猫、回来做客的、正要去新家的）
    var ownCats: [CatController] {
        cats.filter { c in records.contains { $0.id == c.id } }
    }

    /// 家里一共几只自己的宠物（猫、狗、蛇、鱼缸里的鱼）
    var residentPetCount: Int {
        StarterSetup.residentCount(cats: records.count, dogs: dogRecords.count,
                                   snakes: save.snakes?.count ?? 0, fish: save.aquarium?.creatures.count ?? 0,
                                   tigers: save.tigers?.count ?? 0)
    }

    /// 没有猫的时候，菜单和面板上"代表全家"的那一只：先看狗，再看蛇、鱼缸，最后看开局选的是什么
    func featuredPet() -> (kind: StarterPet, name: String) {
        if let dog = dogs.first(where: { !$0.isVisitor }) { return (.dog, dog.name) }
        if let tiger = save.tigers?.first { return (.tiger, tiger.name) }
        if let snake = save.snakes?.first { return (.snake, snake.name) }
        if let tank = save.aquarium, !tank.creatures.isEmpty {
            return (.aquarium, tank.creatures.map(\.name).joined(separator: L10n.isEnglish ? " & " : "和"))
        }
        if let first = records.first { return (.cat, first.name) }
        return (save.starter ?? .cat, "")
    }

    /// 没有猫时信息面板上的头像
    func householdPortrait() -> CGImage? {
        guard !awaitingStarter else { return nil }
        switch featuredPet().kind {
        case .dog: return dogs.first(where: { !$0.isVisitor })?.book.portrait()
        case .snake: return StarterArt.snake(base: room.art.palette)
        case .aquarium: return StarterArt.tank(base: room.art.palette)
        case .tiger: return room.tigers.first?.book.portrait()
        case .cat: return nil
        }
    }

    /// 教程气泡要指的"它"在哪：蛇、鱼缸自己登记的位置 → 狗 → 找不到就是 nil（气泡摆在屏幕下方）
    func starterPetFrame() -> CGRect? {
        let kind = featuredPet().kind
        if let f = starterFrames[kind]?() { return f }
        if let dog = dogs.first(where: { !$0.isVisitor && !$0.isOut }) { return dog.spriteFrame }
        return nil
    }

    /// 没有猫时菜单和面板显示的东西（猫的数值都不显示）
    func householdMenuInfo() -> MenuInfo {
        let companion = Format.duration(clock.total)
        var info = MenuInfo(title: "", coatLine: "",
                            companionLine: L10n.tr("Companion: \(companion)", "陪伴时长：\(companion)", "陪伴時長：\(companion)"),
                            growthLine: "", fedLine: "", isHidden: save.userHidden)
        info.isHousehold = true
        info.companionText = companion
        info.canRename = false
        info.canGiveAway = false
        info.giveAwayTitle = L10n.tr("🏡 Your little home", "🏡 你的小家", "🏡 你的小家")
        if awaitingStarter {
            info.title = L10n.tr("Choose your first pet", "选你的第一只宠物", "選你的第一隻寵物")
            info.name = info.title
            info.growthLine = L10n.tr("Pick one in the window on your screen", "在屏幕中间的小窗口里选一个吧", "在螢幕中間的小視窗裡選一個吧")
            return info
        }
        info.canAdopt = records.count < 2 && hasRoom(forCat: true)
        let (kind, name) = featuredPet()
        let count = residentPetCount
        info.name = name.isEmpty ? L10n.tr("Your home", "你的小家", "你的小家") : name
        info.stageName = kind.displayName
        switch kind {
        case .dog:
            let dog = dogs.first(where: { !$0.isVisitor })
            info.coatSummary = dog?.look.summary ?? ""
            info.fedLine = dog.map { L10n.tr("Wants a walk: \(Int(($0.walkNeed * 100).rounded()))%", "想出门：\(Int(($0.walkNeed * 100).rounded()))%", "想出門：\(Int(($0.walkNeed * 100).rounded()))%") } ?? ""
        case .snake:
            info.coatSummary = L10n.tr("Loves warm, quiet corners", "喜欢暖暖的、安静的角落", "喜歡暖暖的、安靜的角落")
        case .tiger:
            info.coatSummary = L10n.tr("Loves naps and pouncing on toys", "爱睡觉，爱扑玩具", "愛睡覺，愛撲玩具")
        case .aquarium:
            let n = save.aquarium?.creatures.count ?? 0
            info.coatSummary = L10n.tr("\(n) little swimmers", "\(n) 个小家伙在游泳", "\(n) 個小傢伙在游泳")
        case .cat:
            info.coatSummary = ""
        }
        let countText = count > 1 ? L10n.tr(" (\(count) pets)", "（共 \(count) 只）", "（共 \(count) 隻）") : ""
        info.title = (name.isEmpty ? info.name : "\(name) · \(kind.displayName)") + countText
        info.coatLine = info.coatSummary
        info.growthLine = stray != nil
            ? L10n.tr("A stray is visiting! Right-click it to take it in", "有只流浪猫来串门了！右键它可以收养", "有隻流浪貓來串門了！右鍵牠可以收養")
            : L10n.tr("Stray cats drop by now and then", "流浪猫偶尔会来串门", "流浪貓偶爾會來串門")
        info.householdNote = L10n.tr(
            "No cats live here yet. Keep the bowl and fountain filled: a stray who eats here comes back, and you can take one in, or adopt a cat below.",
            "家里还没有猫。碗和饮水机记得加满：吃过饭的流浪猫会常来，右键它就能收养；也可以点下面的按钮领养一只。",
            "家裡還沒有貓。碗和飲水機記得加滿：吃過飯的流浪貓會常來，右鍵牠就能收養；也可以點下面的按鈕領養一隻。")
        info.traitLine = L10n.tr("Pets at home: \(count)", "家里的宠物：\(count) 只", "家裡的寵物：\(count) 隻")
        return info
    }
}
