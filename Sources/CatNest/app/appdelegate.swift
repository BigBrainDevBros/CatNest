#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif
#if canImport(ServiceManagement) && !WINSHIM
import ServiceManagement
#endif


/// App 的"总管"：启动时把存档、计时器、猫、玩具、菜单栏都装配好，并监听系统事件。
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var options: LaunchOptions
    let store = SaveStore()
    let clock = CompanionClock()
    // 感叹号 = "隐式解包可选值"：启动后一定会被赋值，之后当普通值用
    var save: SaveData!
    var records: [CatRecord] = []       // 每只猫的存档记录，和 loop.cats 一一对应（用 id 找）
    var loop: GameLoop!
    var room: Playroom!
    var infoPanel: InfoPanelController!
    var shop: ShopPanelController!              // 小鱼干商店（见 AppShop.swift）
    #if canImport(AppKit) && !WINSHIM
    var settingsPanel: SettingsPanelController?
    var collectionPanel: CollectionPanelController?
    var updater: Updater?                       // 检查新版本、一键更新（见 AppUpdate.swift）
    #endif
    let audioCues = AudioCues()
    var catnipUntil = Date.distantPast          // 猫薄荷的劲儿什么时候过去（过去之前不能再撒）
    var tutorial: TutorialController!
    var statusBar: StatusBarController!
    var panelCatID: UUID?               // 信息面板现在显示的是哪只猫
    var stray: StrayVisit?              // 正在串门的流浪猫（见 AppStray.swift）
    var giveaway = GiveawayState()      // 送走的宠物、回来做客（见 AppGiveaway.swift）
    // 小狗（见 AppDog.swift）
    var dogRecords: [DogRecord] = []            // 每只狗的存档记录，和 room.dogs 一一对应（用 id 找）
    var dogPanel: DogPanelController!           // 右键小狗弹出的面板
    var panelDogID: UUID?                       // 小狗面板现在显示的是哪只狗
    var walk: WalkController?                   // 正在散步的窗口
    var walkNeedAtStart = 0.0                   // 出门时它有多想出门（决定有没有额外奖励）
    var nextDogLook = DogLook.random()          // 商店里下一只能领养的狗长什么样
    let snakeKeeper = SnakeKeeper()             // 蛇的面板、商店里下一条蛇（见 AppSnake.swift）
    let critterKeeper = CritterKeeper()         // 小鸟和仓鼠的面板（见 AppCritter.swift）
    let tigerKeeper = TigerKeeper()             // 小老虎的面板（见 AppTiger.swift）
    private var userWasAway = false
    // 下面这些给 AppGameplay.swift 里的玩法逻辑用
    var diaryThrottle: [String: Date] = [:]     // 同一类事多久才再记一次日记
    var lastKeyCount: UInt32 = 0                // 上次看到的"按键总次数"
    var typingTicks = 0                         // 连续几个 1.5 秒都在飞快打字
    var nextTypeAlongAt = Date.distantPast
    var idleVisited = false                     // 这次发呆期间已经有猫来陪过了
    var lastHour = -1
    var launchedAt = Date()
    var shopIconCache: [String: CGImage] = [:]
    var workflowContext: WorkflowContext = .normal
    var workflowFrontmostBundleID: String?
    var study = StudyState()            // 学习模式（见 AppStudy.swift）
    var missYou = MissYouState()        // 好久没见的通知（见 MissYou.swift）
    private var slowTickCount = 0
    private var fullscreenRecheck: Timer?
    // 开局选第一只动物（见 AppStarter.swift、StarterPicker.swift）
    var awaitingStarter = false                 // 全新存档，还没选：这时不存档、不来流浪猫
    var starterPicker: StarterPickerController?
    var starterRoll: StarterRoll?               // 选择面板上"摇"好的样子和名字
    var fullscreenRoom: FullscreenRoomController?   // 全屏小屋（开着时不是 nil，见 FullscreenRoom.swift）
    var playground: PlaygroundController?           // 游乐场窗口（开着时不是 nil，见 Playground.swift；只有 Mac 有）
    var play = PlayState()                      // 一起玩：激光笔、逗猫棒、击掌……（见 AppInteractions.swift）
    /// 选好以后调用（蛇、鱼缸的代码在这里登记：根据 save.snakes / save.aquarium 把它们摆到桌面上）
    var starterChosenHooks: [@MainActor (StarterPet) -> Void] = []
    /// 教程气泡要指着"它"的时候，它在哪（蛇、鱼缸的代码在这里登记自己的位置）
    var starterFrames: [StarterPet: @MainActor () -> CGRect?] = [:]

    var cats: [CatController] { loop.cats }
    /// 信息面板上的那只猫。一只猫都没有（开局选了狗、蛇、鱼缸）时是 nil
    var panelCat: CatController? { cats.first { $0.id == panelCatID } ?? ownCats.first }

    init(options: LaunchOptions) {
        self.options = options
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Log.enabled = options.debugLog
        NSApp.setActivationPolicy(.accessory)       // 不在 Dock 里显示图标

        // --debug-starter：不读真存档，用一个只在内存里的新存档（store 不写文件）
        if !options.debugStarter, let loaded = store.load() {
            save = loaded
        } else {
            save = SaveData.newCat()
            awaitingStarter = true              // 全新存档：先选第一只动物
            store.isScratch = true              // 选好之前什么都不写；--debug-starter 一直不写
        }
        if let rawLang = save.language, let lang = AppLanguage(rawValue: rawLang) {
            L10n.override = lang
        }
        clock.start(from: save.companionSeconds)

        // 大小：必须在创建任何窗口之前定下来
        if let s = save.scale, CatCanvas.sizeSteps.contains(CGFloat(s)) { CatCanvas.pixelSize = CGFloat(s) }

        // 老存档只有一只猫（信息散在外层），把它搬进 cats 列表。
        // 只有 cats 这一项完全没有（nil）才算老存档；空列表 = 这家现在没有猫（开局选了别的、或者猫送走了）
        records = save.cats ?? []
        if StarterSetup.shouldMigrateLegacyCat(save, awaitingStarter: awaitingStarter) {
            records = [CatRecord(name: save.name, coat: save.coat, sex: Bool.random() ? .female : .male,
                                 needs: save.needs ?? Needs(), feedCount: save.feedCount, lastFedAt: save.lastFedAt)]
        }
        prepareGameplay()
        Log.debug("读取存档：\(records.map { "\($0.name)\($0.sex.symbol)" }.joined(separator: "、"))，陪伴 \(Format.duration(clock.total))，大小 \(CatCanvas.sizePercent)%")

        room = Playroom(states: save.toys, food: save.bowlFood ?? 1, water: save.water ?? 1,
                        treats: save.treats, treatDay: save.treatDay,
                        unlocked: save.unlockedToys.map { Set($0.compactMap(ToyKind.init(rawValue:))) },
                        feeder: save.feederLevel ?? 0, feederStock: save.feederStock ?? 0, tank: save.tankLevel ?? 0,
                        treePieces: options.debugTree ? CatTree.maxPieces : (save.treePieces ?? 0), treeOffset: save.treeOffset)
        room.tree.onMoved = { [unowned self] in self.persist() }
        // 送的小家（猫的小房子、蛇的饲养箱）：读回上次的位置，挪了就存档
        for (key, state) in save.petHomes ?? [:] {
            if let kind = PetHomeKind(rawValue: key) { room.homeStates[kind] = state }
        }
        room.onHomeMoved = { [unowned self] in self.persist() }
        room.treats.onBuyRequest = { [unowned self] in self.buyTreats(1) }
        room.onUnlockRequest = { [unowned self] toy in self.unlock(toy) }          // 柜子和玩具
        room.onRefill = { [unowned self] _ in self.completeWish(.refillBowl) }
        room.social.onSocialEvent = { [unowned self] text, kind, pair in
            self.writeDiary(text, key: "social-\(kind.rawValue)", every: 1800)
            if pair == .dogCat { self.checkMilestones() }
            if pair == .dogDog { self.checkMilestones() }
        }
        room.applyTheme(save.activeTheme ?? .classicWood)
        loop = GameLoop(room: room)
        loop.clockNow = { [unowned self] in self.clock.total }
        loop.onBirth = { [unowned self] mother, father in self.birth(mother, father) }
        loop.areRelated = { [unowned self] a, b in
            guard let ra = self.record(of: a), let rb = self.record(of: b) else { return false }
            return Kinship.related(ra, rb)
        }
        loop.kittensTogether = { [unowned self] a, b in
            guard let ra = self.record(of: a), let rb = self.record(of: b) else { return 0 }
            return Kinship.kittens(of: ra, and: rb, among: self.records)
        }
        for (i, record) in records.enumerated() {
            let cat = makeCat(record)
            if i == 0 { cat.debugPlayKind = options.debugPlay }
            loop.add(cat)
        }
        setupDogs()
        setupDogHouse()                     // 狗窝（见 AppDogHouse.swift）
        setupSnakes()                       // 蛇（见 AppSnake.swift）
        setupTigers()                       // 小老虎（见 AppTiger.swift）
        setupCritters()                     // 小鸟和仓鼠（见 AppCritter.swift）
        setupAquarium()                     // 鱼缸（见 AppAquarium.swift）
        // "隐藏猫咪"只在这一次运行里有效：每次打开 App 都把猫显示出来。
        // 不然上次隐藏过、这次打开就什么都看不到，像是没打开一样。
        save.userHidden = false

        statusBar = StatusBarController()
        statusBar.infoProvider = { [unowned self] in self.menuInfo(for: self.panelCat) }
        statusBar.onFeed = { [unowned self] in                // 菜单栏：猫粮和水一起加满
            self.room.refill(self.room.bowl)
            self.room.refill(self.room.fountain)
        }
        GhostMode.enabled = save.ghostMode == true
        statusBar.onToggleHidden = { [unowned self] in self.setUserHidden(!self.save.userHidden) }
        statusBar.onToggleCalm = { [unowned self] in self.toggleManualCalm() }
        statusBar.onToggleGhost = { [unowned self] in self.toggleGhostMode() }
        statusBar.onToggleFullscreen = { [unowned self] in self.toggleHideInFullscreen() }
        statusBar.onTutorial = { [unowned self] in self.startTutorial() }
        statusBar.onCollection = { [unowned self] in self.openCollection() }
        statusBar.onSettings = { [unowned self] in self.openSettings() }
        statusBar.onRefillTreats = { [unowned self] in self.refillTreats() }
        statusBar.onShop = { [unowned self] in self.openShop(near: nil) }
        statusBar.onRedeemPromo = { [unowned self] in self.redeemPromoCode() }
        statusBar.onWalkDog = { [unowned self] in
            if let dog = self.dogMostWantingWalk { self.startWalk(dog) }
        }
        statusBar.onUpdate = { [unowned self] in self.installUpdate() }
        setupUpdater()
        shop = ShopPanelController()
        shop.infoProvider = { [unowned self] in self.shopInfo() }
        shop.onBuy = { [unowned self] id in self.buy(id) }
        shop.onRedeem = { [unowned self] in self.redeemPromoCode() }
        statusBar.onChangeLanguage = { [unowned self] lang in self.setLanguage(lang) }
        statusBar.refresh()

        // 右键猫 / 玩具 / 柜子：弹出信息面板
        infoPanel = InfoPanelController()
        infoPanel.infoProvider = { [unowned self] in self.menuInfo(for: self.panelCat) }
        infoPanel.portraitProvider = { [unowned self] in self.panelCat?.portrait() ?? self.householdPortrait() }
        infoPanel.onFeed = { [unowned self] in self.room.refill(self.room.bowl) }
        infoPanel.onWater = { [unowned self] in self.room.refill(self.room.fountain) }
        infoPanel.onToggleCabinet = { [unowned self] in self.room.toggleCabinet() }
        infoPanel.onAdopt = { [unowned self] in self.adopt() }
        infoPanel.onRename = { [unowned self] in
            if let cat = self.panelCat { self.rename(cat) }
        }
        infoPanel.onScale = { [unowned self] step in self.changeScale(by: step) }
        infoPanel.onToggleHidden = { [unowned self] in self.setUserHidden(!self.save.userHidden) }
        infoPanel.onQuit = { NSApp.terminate(nil) }
        infoPanel.onShop = { [unowned self] anchor in self.openShop(near: anchor) }
        infoPanel.onRedeem = { [unowned self] in self.redeemPromoCode() }
        infoPanel.onSwitchCat = { [unowned self] step in self.switchPanelCat(by: step) }
        setupGiveaway()                 // 送人、接回家的按钮
        room.onRightClick = { [unowned self] rect in self.showPanel(for: self.cats.first, near: rect) }   // 没有猫：显示"全家"
        room.onTreeRightClick = { [unowned self] in self.removeCatTree() }
        setupInteractions()             // 激光笔、拍照、全屏小屋……（见 AppInteractions.swift）

        loop.start()
        if options.debugCabinet { room.runCabinetDemo() }
        if options.debugTreat { room.treats.runDemo() }
        if options.debugKibble { room.treats.runKibbleDemo() }
        if options.debugTree { room.runTreeDemo() }
        if options.debugShop { after(4) { [unowned self] in self.runShopDemo() } }
        if options.debugWalk { runWalkDemo() }

        // 新手教程：只有全新的存档（tutorialDone == false）才自动弹；等猫落地了再出来
        tutorial = TutorialController()
        tutorial.targetFrame = { [unowned self] target in self.tutorialFrame(target) }
        tutorial.onFinish = { [unowned self] in
            self.save.tutorialDone = true
            self.persist()
        }
        if awaitingStarter {
            loop.hiddenByUser = true                    // 选好之前桌面上先什么都不放
            after(0.8) { [unowned self] in self.showStarterPicker() }
        } else if save.tutorialDone == false || options.debugTutorial {
            after(2.5) { [unowned self] in self.startTutorial() }
        }
        if options.debugPanel { after(3) { [unowned self] in self.debugShowPanel() } }
        if options.debugRename { after(3) { [unowned self] in self.debugRename() } }
        if options.debugBreed { after(2.5) { [unowned self] in self.debugBreed() } }
        observeSystemEvents()
        setupMissYou()                      // 好久没见的通知（见 MissYou.swift）
        if options.debugStudy {
            after(2) { [unowned self] in self.startStudyMode() }
            after(5) { [unowned self] in self.beginStudying() }
        }
        startTimers()
        audioCues.enabled = save.soundEnabled ?? false
        audioCues.volume = save.soundVolume ?? 0.35
        checkSeasonalGreeting()
        checkFullscreen()
        persist()
    }

    private func checkSeasonalGreeting() {
        let current = DeskSeason.currentKey()
        guard save.lastSeasonKey != current.key else { return }
        save.lastSeasonKey = current.key
        addFish(DeskSeason.seasonalBonusFish)
        writeDiary(current.season.diaryGreeting)
    }

    func applicationWillTerminate(_ notification: Notification) {
        room.leaveNeatMode()                // 专注整洁中退出：先把东西放回原样再存档
        walk?.close()                       // 正在散步：算它散完了这一段，再存档
        refreshMissYou(force: true)         // 关掉了：从现在起 24 小时没回来，就提醒你
        persist()
        store.flush()
    }

    // MARK: - 猫

    /// 根据存档记录创建一只猫
    func makeCat(_ r: CatRecord) -> CatController {
        let cat = CatController(id: r.id, name: r.name, sex: r.sex, coat: r.coat, stage: stage(for: r))
        cat.needs = r.needs
        if let v = options.debugNeeds, v.count >= 4 {       // 第 5 个数是水分，可以不写
            cat.needs = Needs(fullness: v[0], energy: v[1], mood: v[2], bond: v[3], hydration: v.count > 4 ? v[4] : 0.8)
        }
        cat.breedReadyAt = r.breedReadyAt
        cat.kidCount = r.kids ?? 0
        cat.debugSleepOnLand = options.debugSleep
        cat.debugFast = options.debugFast
        cat.onAte = { [unowned self, unowned cat] in        // 猫自己去碗里吃了一顿：记一笔
            self.updateRecord(of: cat) {
                $0.feedCount += 1
                $0.lastFedAt = Date()
            }
        }
        cat.traits = Set(r.traits ?? [])
        cat.quirk = r.quirk
        cat.affinities = r.affinities ?? [:]
        cat.favToy = r.favToy.flatMap(ToyKind.init(rawValue:))
        cat.equippedAccessory = r.equippedAccessory
        cat.onEvent = { [unowned self, unowned cat] event in self.handle(event, from: cat) }
        cat.ownerHabitsProvider = { [weak self] in self?.save.ownerHabits }
        cat.onOwnerHabit = { [weak self] isBelly in
            guard let self else { return }
            var habits = self.save.ownerHabits ?? OwnerHabits()
            habits.recordHour(Calendar.current.component(.hour, from: Date()))
            if isBelly { habits.bellyRubCount += 1 } else { habits.strokeCount += 1 }
            self.save.ownerHabits = habits
        }
        cat.onRightClick = { [unowned self, unowned cat] in self.showPanel(for: cat, near: cat.spriteFrame) }
        cat.onPetClick = { [unowned self] cat in self.catClicked(cat) }     // 双击 = 击掌
        return cat
    }

    /// 年龄 = 陪伴时钟现在的读数 - 它出生 / 被领养时的读数
    func age(of r: CatRecord) -> Double { max(0, clock.total - r.bornAt) }

    func stage(for r: CatRecord) -> LifeStage {
        options.previewStage ?? LifeStage(companionSeconds: age(of: r))
    }

    /// 找这只猫的存档记录。流浪猫不在 records 里，它的记录临时放在 stray 里
    func record(of cat: CatController) -> CatRecord? {
        if let r = records.first(where: { $0.id == cat.id }) { return r }
        if let s = stray, s.cat === cat { return s.record }
        return giveawayRecord(of: cat)              // 回来做客的猫、正去新家的猫
    }

    func updateRecord(of cat: CatController, _ change: (inout CatRecord) -> Void) {
        if let i = records.firstIndex(where: { $0.id == cat.id }) {
            change(&records[i])
        } else if stray?.cat === cat {
            change(&stray!.record)
        } else {
            updateVisitorRecord(of: cat, change)    // 回来做客的猫
        }
    }

    func freshName() -> String {
        var used = Set(records.map(\.name) + dogRecords.map(\.name))
        if let n = save.strayFriend?.name { used.insert(n) }     // 流浪猫的名字也别重
        if let n = stray?.record.name { used.insert(n) }
        used.formUnion(givenNames)                              // 送走的宠物的名字也别重
        used.formUnion(room?.snakes.map(\.name) ?? [])          // 蛇的名字也别重
        let pool = SaveData.localizedNames
        return pool.filter { !used.contains($0) }.randomElement()
            ?? L10n.tr("Cat \(records.count + 1)", "小猫\(records.count + 1)", "小貓\(records.count + 1)")
    }

    /// 领养第二只猫（性别和第一只相反，这样以后能生小猫）
    private func adopt() {
        if panelCat?.isStray == true {  // 面板上是流浪猫："收养它"
            adoptStray()
            return
        }
        guard records.count < 2, hasRoom(forCat: true), !awaitingStarter else { return }
        // 有一只猫：性别和它相反；一只都没有：随便
        let sex: Sex = records.first?.sex.other ?? (Bool.random() ? .female : .male)
        var r = CatRecord(name: freshName(), coat: .random(), sex: sex)
        r.bornAt = clock.total
        fillPersonality(&r)
        records.append(r)
        loop.add(makeCat(r))
        writeDiary(L10n.tr("You adopted \(r.name)", "你领养了\(r.name)", "你領養了\(r.name)"))
        Log.debug("领养了新猫：\(r.name)\(r.sex.symbol)（\(r.coat.summary)）")
        statusBar.refresh()
        persist()
    }

    /// 生小猫了
    private func birth(_ mother: CatController, _ father: CatController) {
        guard hasRoom(forCat: true) else { return }
        let rest: Double = options.debugFast ? 20 : 12 * 3600       // 爸爸妈妈要休息 12 个陪伴小时才能再生
        mother.breedReadyAt = clock.total + rest
        father.breedReadyAt = clock.total + rest
        mother.needs.cheer(0.2)
        father.needs.cheer(0.2)
        var r = CatRecord(name: freshName(), coat: Coat.inherit(mother.coat, father.coat), sex: Bool.random() ? .female : .male)
        r.bornAt = clock.total
        r.parents = [mother.name, father.name]
        r.parentIDs = [mother.id.uuidString, father.id.uuidString]
        r.traits = Trait.inherit(record(of: mother)?.traits ?? [], record(of: father)?.traits ?? [])
        fillPersonality(&r)
        r.affinities = [mother.id.uuidString: 0.75, father.id.uuidString: 0.75]
        for parent in [mother, father] {
            parent.affinities[r.id.uuidString] = 0.75
            updateRecord(of: parent) {
                $0.affinities = parent.affinities
            }
        }
        for parent in [mother, father] {
            parent.kidCount += 1
            updateRecord(of: parent) { $0.kids = ($0.kids ?? 0) + 1 }
        }
        addFish(10)
        awardBadge(.firstLitter)
        writeDiary(L10n.tr("\(mother.name) and \(father.name) had a kitten: \(r.name)", "\(mother.name)和\(father.name)生了一只小猫：\(r.name)", "\(mother.name)和\(father.name)生了一隻小貓：\(r.name)"))
        records.append(r)
        let kitten = makeCat(r)
        loop.add(kitten)
        kitten.pos = CGPoint(x: mother.pos.x + 20, y: mother.pos.y + 30)   // 出现在妈妈旁边
        kitten.celebrate()
        Log.debug("🎉 \(mother.name) 和 \(father.name) 生了小猫 \(r.name)\(r.sex.symbol)（\(r.coat.summary)）")
        if mother.isStray || father.isStray { strayHadKitten() }
        statusBar.refresh()
        persist()
    }

    /// 还没改过名，或者手里有改名卡，就能改
    private func canRename(_ r: CatRecord) -> Bool {
        RenameCard.canRename(renamed: r.renamed == true, cards: renameCards)
    }

    /// 弹出一个输入框给猫改名。第一次免费，之后每次用一张改名卡
    private func rename(_ cat: CatController) {
        guard let r = record(of: cat), canRename(r) else { return }
        let usesCard = r.renamed == true
        let typed = askText(
            title: L10n.tr("Rename \(r.name)", "给 \(r.name) 改名", "給 \(r.name) 改名"),
            message: usesCard
                ? L10n.tr("Up to 12 characters. This uses 1 rename card (you have \(renameCards)).",
                          "最多 8 个字。这次会用掉 1 张改名卡（你有 \(renameCards) 张）。",
                          "最多 8 個字。這次會用掉 1 張改名卡（你有 \(renameCards) 張）。")
                : L10n.tr("Up to 12 characters. The first rename is free; after that you need a rename card from the shop.",
                          "最多 8 个字。第一次改名免费，以后再改要用商店里的改名卡。",
                          "最多 8 個字。第一次改名免費，以後再改要用商店裡的改名卡。"),
            text: r.name,
            ok: L10n.tr("Rename", "改名", "改名"),
            cancel: L10n.tr("Cancel", "取消", "取消"))
        guard let typed else { return }
        let maxLen = L10n.isEnglish ? 12 : 8
        let name = String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxLen))
        guard !name.isEmpty, name != r.name else { return }     // 没填或者没变：不算改过
        Log.debug("\(r.name) 改名叫 \(name)")
        cat.name = name
        save.renameCards = RenameCard.cardsLeft(renamed: usesCard, cards: renameCards)
        updateRecord(of: cat) {
            $0.name = name
            $0.renamed = true
        }
        cat.celebrate()
        statusBar.refresh()
        infoPanel.refreshIfVisible()
        persist()
    }

    // MARK: - 大小

    /// 换一档大小。所有窗口的尺寸都是创建时定的，所以存好之后让 App 自己重启一次
    func changeScale(by step: Int) {
        let steps = CatCanvas.sizeSteps
        let i = steps.firstIndex(of: CatCanvas.pixelSize) ?? 3
        let j = min(max(i + step, 0), steps.count - 1)
        guard j != i else { return }
        let pct = Int((steps[j] / 3 * 100).rounded())
        guard confirm(
            title: L10n.tr("Change Size to \(pct)%?", "要将大小改为 \(pct)% 吗？", "要將大小改為 \(pct)% 嗎？"),
            message: L10n.tr(
                "CatNest will restart to apply the new size. Your progress is saved.",
                "更改大小需要重启 CatNest，你的猫咪和存档都会保留。",
                "更改大小需要重啟 CatNest，你的貓咪和存檔都會保留。"
            ),
            ok: L10n.tr("Restart", "重启", "重啟"),
            cancel: L10n.tr("Cancel", "取消", "取消")) else { return }
        save.scale = Double(steps[j])
        persist()
        store.flush()
        Log.debug("大小改成 \(pct)%，重启")
        let again = Process()
        guard let execURL = Bundle.main.executableURL else { return }
        again.executableURL = execURL
        again.arguments = Array(CommandLine.arguments.dropFirst())
        do {
            try again.run()
            NSApp.terminate(nil)
        } catch {
            Log.debug("Failed to relaunch CatNest: \(error)")
        }
    }

    // MARK: - 定时任务

    private func startTimers() {
        makeTimer(1.5, tolerance: 0.3) { [unowned self] in self.slowTick() }
        makeTimer(60, tolerance: 5) { [unowned self] in self.persist() }
    }

    /// 每 1.5 秒：检查全屏、你有没有回来、有没有猫长大
    private func slowTick() {
        slowTickCount += 1
        if save.hideInFullscreen == true || slowTickCount % 4 == 0 {
            checkFullscreen()
        }
        checkUserReturned()
        gameplayTick()
        strayTick()
        giveawayTick()
        studyTick()
        missYouTick()
        for cat in cats {
            guard let r = record(of: cat) else { continue }
            let s = stage(for: r)
            if s != cat.stage {
                Log.debug("\(cat.name) 长大了！\(cat.stage.displayName) → \(s.displayName)")
                cat.stage = s
                cat.celebrate()
                addFish(5)
                writeDiary(L10n.tr("\(cat.name) grew into a \(s.displayName)", "\(cat.name)长大了，现在是\(s.displayName)", "\(cat.name)長大了，現在是\(s.displayName)"))
                persist()
            }
        }
    }

    /// 多久没碰鼠标键盘了。离开 3 分钟以上再回来，猫会迎接你（不需要任何系统权限）
    private func checkUserReturned() {
        let idle = SystemInput.idleSeconds()
        if idle > (options.debugFast ? 8 : 180) {
            userWasAway = true
        } else if userWasAway && idle < 3 {
            userWasAway = false
            cats.forEach { $0.greet() }
        }
    }

    /// 全屏时猫不躲起来，但那块屏幕上没有 Dock 了 —— 记下来，地形会按"没有 Dock"算
    func checkFullscreen() {
        let frames = WindowScanner.fullscreenScreens().map(\.frame)
        if frames != Desk.fullscreenFrames {
            Log.debug(frames.isEmpty ? "全屏结束，Dock 回来了" : "检测到全屏 App：这块屏幕没有 Dock 了")
            Desk.fullscreenFrames = frames
        }
        let shouldHide = (save.hideInFullscreen == true) && !frames.isEmpty
        if loop.pausedForFullscreen != shouldHide {
            loop.pausedForFullscreen = shouldHide
        }
        evaluateWorkflow(hasFullscreen: !frames.isEmpty)
    }

    func evaluateWorkflow(hasFullscreen: Bool) {
        let config = save.workflowConfig ?? WorkflowConfig()
        let state = WorkflowMonitor.currentState(
            hasFullscreen: hasFullscreen,
            config: config,
            manualCalm: (save.calmModeManual == true) || isStudying
        )
        workflowContext = state.context
        if let bid = state.frontmostBundleID, bid != workflowFrontmostBundleID {
            var habits = save.ownerHabits ?? OwnerHabits()
            habits.recordApp(bid)
            save.ownerHabits = habits
        }
        workflowFrontmostBundleID = state.frontmostBundleID
        let shouldPause = state.mode == .hidden
        let shouldCalm = state.mode == .calm
        if loop.pausedForWorkflow != shouldPause { loop.pausedForWorkflow = shouldPause }
        if loop.calmMode != shouldCalm { loop.calmMode = shouldCalm }
        audioCues.isSilenced = loop.calmMode || loop.pausedForWorkflow || loop.pausedForFullscreen || save.userHidden
        syncNeatMode()
    }

    func toggleManualCalm() {
        save.calmModeManual = !(save.calmModeManual ?? false)
        evaluateWorkflow(hasFullscreen: !Desk.fullscreenFrames.isEmpty)
        statusBar.refresh()
        persist()
    }

    func toggleGhostMode() {
        let next = !(save.ghostMode ?? false)
        save.ghostMode = next
        GhostMode.enabled = next
        statusBar.refresh()
        persist()
    }

    func persist() {
        for cat in cats {
            updateRecord(of: cat) {
                $0.needs = cat.needs
                $0.breedReadyAt = cat.breedReadyAt
                $0.affinities = cat.affinities
            }
        }
        save.companionSeconds = clock.total
        save.toys = room?.saveStates()
        save.bowlFood = room?.bowl.level
        save.water = room?.fountain.level
        if let room {
            save.feederLevel = room.bowl.upgrade
            save.feederStock = room.bowl.stock
            save.tankLevel = room.fountain.upgrade
            if !options.debugTree { save.treePieces = room.tree.pieces }   // 测试时搭满的爬架不存
            save.treeOffset = room.tree.offset.map(Double.init)
            saveDogHouse()
            saveAquarium()
            let homes = room.currentHomeStates()
            save.petHomes = homes.isEmpty ? save.petHomes : Dictionary(uniqueKeysWithValues: homes.map { ($0.key.rawValue, $0.value) })
        }
        save.treats = room?.treats.savedCount
        save.treatDay = room?.treats.day
        if let room { save.unlockedToys = room.unlockedKinds.map(\.rawValue) }
        save.cats = records
        rememberStray()
        syncGivenPets()
        if room != nil { syncDogRecords() }
        syncSnakeRecords()                          // 蛇（见 AppSnake.swift）
        syncTigerRecords()                          // 小老虎（见 AppTiger.swift）
        syncCritterRecords()                        // 小鸟和仓鼠（见 AppCritter.swift）
        if let first = records.first {              // 外层这几项留着，万一换回旧版本还能读
            save.name = first.name
            save.coat = first.coat
            save.feedCount = first.feedCount
            save.lastFedAt = first.lastFedAt
            save.needs = first.needs
        }
        store.save(save)
    }

    /// 开始新手教程（第一次启动，或者从菜单栏点"新手教程"）
    func startTutorial() {
        guard !awaitingStarter else { return }              // 还没选第一只动物
        infoPanel.close()
        if save.userHidden { setUserHidden(false) }         // 猫藏着就没法指给你看了
        if let first = cats.first(where: { !$0.isStray }) {
            tutorial.start(catName: first.name)
        } else {
            // 一只猫都没有：按开局选的动物讲（狗、蛇、鱼缸）
            let (kind, name) = featuredPet()
            tutorial.start(steps: TutorialStep.all(starter: kind, petName: name))
        }
        if options.debugTutorial { tutorial.autoAdvance() }
    }

    /// 教程气泡要指的东西现在在哪
    private func tutorialFrame(_ target: TutorialStep.Target) -> CGRect? {
        guard !save.userHidden, let room else { return nil }
        switch target {
        case .cat: return cats.first?.spriteFrame ?? starterPetFrame()
        case .pet: return starterPetFrame()
        case .feeders: return room.bowl.frame.union(room.fountain.frame)
        case .treats: return room.treats.frame
        case .cabinet: return room.cabinet.frame
        case .menuBar: return statusBar.iconFrame
        case .stray: return stray?.cat.spriteFrame
        case .visitor: return giveawayNoteFrame
        }
    }

    private func debugShowPanel() {
        showPanel(for: cats.first, near: cats.first?.spriteFrame ?? room.cabinet.frame)
    }

    private func debugRename() {
        if let cat = cats.first { rename(cat) }
    }

    private func debugBreed() {
        if records.count < 2 { adopt() }
        Log.debug("[调试] 现在有 \(records.count) 只猫")
    }

    // MARK: - 面板和菜单

    /// cat = nil：一只猫都没有，面板显示"全家"
    private func showPanel(for cat: CatController?, near rect: CGRect) {
        guard !awaitingStarter else { return }
        panelCatID = cat?.id
        infoPanel.show(near: rect)
    }

    func setUserHidden(_ hidden: Bool) {
        save.userHidden = hidden
        refreshMissYou(force: true)         // 藏起来：从现在起数 24 小时
        loop.hiddenByUser = hidden || awaitingStarter       // 还没选第一只动物：一直先藏着
        persist()
    }

    private func toggleHideInFullscreen() {
        save.hideInFullscreen = !(save.hideInFullscreen ?? false)
        checkFullscreen()
        statusBar.refresh()
        persist()
    }

    private func switchPanelCat(by step: Int) {
        guard cats.count > 1 else { return }
        let idx = cats.firstIndex { $0.id == panelCatID } ?? 0
        let next = (idx + step + cats.count) % cats.count
        panelCatID = cats[next].id
    }

    func setLanguage(_ language: AppLanguage) {
        L10n.override = language
        save.language = language.rawValue
        statusBar.refresh()
        infoPanel.refreshIfVisible()
        persist()
    }

    /// 菜单和信息面板要显示的东西。cat = nil：一只猫都没有，显示"全家"（见 AppStarter.swift）
    private func menuInfo(for cat: CatController?) -> MenuInfo {
        guard let cat, let r = record(of: cat) ?? records.first else {
            var info = householdMenuInfo()
            fillShared(&info)
            return info
        }
        let age = age(of: r)
        let stage = stage(for: r)
        var growth = L10n.tr("Already an adult", "已经是大猫啦", "已經是大貓啦")
        if let next = stage.next, let hours = stage.nextStageHours {
            let rem = Format.duration(max(0, hours * 3600 - age))
            growth = L10n.tr("\(rem) until \(next.displayName)", "再陪 \(rem) 长成\(next.displayName)", "再陪 \(rem) 長成\(next.displayName)")
        }
        if options.previewStage != nil { growth += L10n.tr(" (Preview)", "（预览模式）", "（預覽模式）") }
        if cat.isStray {
            growth = strayLine
        } else if let parents = r.parents, parents.count == 2 {
            growth += L10n.tr(" · Child of \(parents[0]) & \(parents[1])", " · \(parents[0])和\(parents[1])的孩子", " · \(parents[0])和\(parents[1])的孩子")
        }
        let fed = r.lastFedAt.map {
            let ago = Format.ago($0)
            return L10n.tr("Last meal: \(ago)", "上次吃饭：\(ago)", "上次吃飯：\(ago)")
        } ?? L10n.tr("No meals yet", "还没吃过饭", "還沒吃過飯")
        // 成长进度：这一阶段的起点到下一阶段之间，已经走了多少
        let startHours: Double = stage == .kitten ? 0 : (stage == .young ? 10 : 40)
        let progress = stage.nextStageHours.map { (age / 3600 - startHours) / ($0 - startHours) } ?? 1
        let countSuffix = records.count > 1
            ? L10n.tr(" (\(records.count) cats)", "（共 \(records.count) 只猫）", "（共 \(records.count) 隻貓）")
            : ""
        let kind = cat.isStray ? L10n.tr("Stray", "流浪猫", "流浪貓") : stage.displayName
        let companion = Format.duration(clock.total)
        var info = MenuInfo(title: "\(r.name) · \(kind)" + countSuffix,
                            coatLine: L10n.tr("Coat: \(r.coat.summary)", "毛色：\(r.coat.summary)", "毛色：\(r.coat.summary)"),
                            companionLine: L10n.tr("Companion: \(companion)", "陪伴时长：\(companion)", "陪伴時長：\(companion)"),
                            growthLine: growth,
                            fedLine: fed,
                            isHidden: save.userHidden)
        info.name = r.name
        info.stageName = stage.displayName
        info.coatSummary = r.coat.summary
        info.companionText = Format.duration(age)
        info.growthProgress = progress
        info.feedCount = r.feedCount
        info.fullness = cat.needs.fullness
        info.energy = cat.needs.energy
        info.mood = cat.needs.mood
        info.hydration = cat.needs.hydration
        info.bondLevel = cat.needs.level
        info.bondLine = cat.needs.nextUnlock.map {
            L10n.tr("Next: \($0)", "下一级：\($0)", "下一級：\($0)")
        } ?? L10n.tr("Max bond level reached", "亲密度已经满级啦", "親密度已經滿級啦")
        info.sexSymbol = r.sex.symbol
        info.canAdopt = cat.isStray ? hasRoom(forCat: true) : (records.count < 2 && hasRoom(forCat: true))
        info.isStray = cat.isStray
        info.canRename = !cat.isStray && canRename(r)
        info.traitLine = traitLine(for: r)
        fillShared(&info)
        decorateGiveaway(&info, for: cat)       // 送人按钮、回来做客的猫
        return info
    }

    /// 不管面板上是哪只猫（或者没有猫）都一样的那些：小鱼干、碗、开关、日记……
    private func fillShared(_ info: inout MenuInfo) {
        info.isHidden = save.userHidden
        info.cabinetOpen = room?.isCabinetOpen ?? false
        info.foodLevel = room?.bowl.level ?? 0
        info.waterLevel = room?.fountain.level ?? 0
        info.sizePercent = CatCanvas.sizePercent
        info.fish = save.fish ?? 0
        info.nextToyPrice = room?.nextToyPrice
        info.diaryLines = diaryLines()
        let missing = room?.treats.missing ?? 0
        info.treatsMissing = missing
        info.treatsCost = missing * TreatShelf.price
        info.catCount = cats.count
        info.hideInFullscreen = save.hideInFullscreen ?? false
        info.calmMode = loop?.calmMode ?? false
        info.ghostMode = save.ghostMode == true
        info.workflowLabel = workflowContext == .normal ? nil : workflowContext.displayName
        if walk == nil, let dog = dogMostWantingWalk {
            info.walkDogTitle = L10n.tr("Walk \(dog.name)", "带\(dog.name)去散步", "帶\(dog.name)去散步")
        }
        info.updateTitle = updateMenuTitle.title
        info.updateBusy = updateMenuTitle.busy
        info.playActions = playMenuActions()
        info.topActions = topMenuActions()
    }

    // MARK: - 系统事件
    // 在哪里"听"这些事，Mac 和 Windows 不一样：见 AppDelegateMac.swift 和 WinApp.swift。

    func systemWillSleep() {
        clock.pause()                       // 电脑睡眠：陪伴时长停止计时
        persist()
        Log.debug("电脑要睡了，暂停计时")
    }

    func systemDidWake() {
        clock.resume()
        Log.debug("电脑醒了，继续计时")
    }

    func displaysDidSleep() {
        loop.pausedForDisplaySleep = true   // 屏幕黑了就别画了
    }

    func displaysDidWake() {
        loop.pausedForDisplaySleep = false
    }

    func spaceOrAppChanged() {
        roomCheckFrontApp()
        checkFullscreen()
        // 切换桌面有动画，等一会儿再检查一次（连着切好几次只算最后一次）
        fullscreenRecheck?.invalidate()
        fullscreenRecheck = makeTimer(0.7, repeats: false) { [weak self] in self?.checkFullscreen() }
    }

    func screensChanged() {
        guard !NSScreen.screens.isEmpty else { return }
        cats.forEach { $0.screensChanged() }
        checkFullscreen()
    }
}
