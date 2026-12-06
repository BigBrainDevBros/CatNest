import AppKit

/// 命令行启动参数
struct LaunchOptions {
    var previewStage: LifeStage?    // --preview-stage：临时看看长大后的样子（不改存档，对所有猫生效）
    var debugLog = false            // --debug：打印状态切换
    var debugSleep = false          // --debug-sleep：落地就睡觉（测 CPU 用）
    var debugFast = false           // --debug-fast：行为加速，方便测试
    var debugPlay: ToyKind?         // --debug-play <玩具>：落地后马上去玩这个玩具
    var debugTutorial = false       // --debug-tutorial：不管是不是第一次，都弹出新手教程
    var debugDepart = false         // --debug-depart：启动几秒后让一只猫去喵星（不看年龄）
    var debugTreat = false          // --debug-treat：自动演示喂猫条
    var debugShop = false           // --debug-shop：临时多给 2000 条小鱼干，把商店里每样东西都买一遍（测试用）
    var debugTree = false           // --debug-tree：临时搭满猫爬架（不存档），自动演示猫在上面的动作
    var debugCabinet = false        // --debug-cabinet：自动演示开柜子、拖玩具
    var debugPanel = false          // --debug-panel：启动 3 秒后自动弹出信息面板
    var debugNeeds: [Double]?       // --debug-needs 饱食,精力,心情,亲密度：临时指定状态（测试用）
    var debugRename = false         // --debug-rename：启动 3 秒后弹出改名输入框
    var debugBreed = false          // --debug-breed：凑够两只猫（配合 --preview-stage adult --debug-fast 测繁殖）
}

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
    var catnipUntil = Date.distantPast          // 猫薄荷的劲儿什么时候过去（过去之前不能再撒）
    var tutorial: TutorialController!
    var statusBar: StatusBarController!
    var panelCatID: UUID?               // 信息面板现在显示的是哪只猫
    private var userWasAway = false
    // 下面这些给 AppGameplay.swift 里的玩法逻辑用
    var diaryThrottle: [String: Date] = [:]     // 同一类事多久才再记一次日记
    var lastKeyCount: UInt32 = 0                // 上次看到的"按键总次数"
    var typingTicks = 0                         // 连续几个 1.5 秒都在飞快打字
    var nextTypeAlongAt = Date.distantPast
    var idleVisited = false                     // 这次发呆期间已经有猫来陪过了
    var lastHour = -1
    var pendingDeparture: UUID?                 // 决定要去喵星、还在等合适时机的猫
    var departureWaitLogged = false             // "主人不在，先等着"只记一次日志
    var launchedAt = Date()
    var shopIconCache: [String: CGImage] = [:]
    private var slowTickCount = 0

    var cats: [CatController] { loop.cats }
    private var panelCat: CatController { cats.first { $0.id == panelCatID } ?? cats[0] }

    init(options: LaunchOptions) {
        self.options = options
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Log.enabled = options.debugLog
        NSApp.setActivationPolicy(.accessory)       // 不在 Dock 里显示图标

        if let loaded = store.load() {
            save = loaded
        } else {
            save = SaveData.newCat()
        }
        if let rawLang = save.language, let lang = AppLanguage(rawValue: rawLang) {
            L10n.override = lang
        }
        clock.start(from: save.companionSeconds)

        // 大小：必须在创建任何窗口之前定下来
        if let s = save.scale, CatCanvas.sizeSteps.contains(CGFloat(s)) { CatCanvas.pixelSize = CGFloat(s) }

        // 老存档只有一只猫（信息散在外层），把它搬进 cats 列表
        records = save.cats ?? []
        if records.isEmpty {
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
        room.treats.onBuyRequest = { [unowned self] in self.buyTreats(1) }
        room.onUnlockRequest = { [unowned self] toy in self.unlock(toy) }          // 柜子和玩具
        loop = GameLoop(room: room)
        loop.clockNow = { [unowned self] in self.clock.total }
        loop.onBirth = { [unowned self] mother, father in self.birth(mother, father) }
        for (i, record) in records.enumerated() {
            let cat = makeCat(record)
            if i == 0 { cat.debugPlayKind = options.debugPlay }
            loop.add(cat)
        }
        // "隐藏猫咪"只在这一次运行里有效：每次打开 App 都把猫显示出来。
        // 不然上次隐藏过、这次打开就什么都看不到，像是没打开一样。
        save.userHidden = false

        statusBar = StatusBarController()
        statusBar.infoProvider = { [unowned self] in self.menuInfo(for: self.panelCat) }
        statusBar.onFeed = { [unowned self] in                // 菜单栏：猫粮和水一起加满
            self.room.refill(self.room.bowl)
            self.room.refill(self.room.fountain)
        }
        statusBar.onToggleHidden = { [unowned self] in self.setUserHidden(!self.save.userHidden) }
        statusBar.onToggleFullscreen = { [unowned self] in self.toggleHideInFullscreen() }
        statusBar.onTutorial = { [unowned self] in self.startTutorial() }
        statusBar.onRefillTreats = { [unowned self] in self.refillTreats() }
        statusBar.onShop = { [unowned self] in self.openShop(near: nil) }
        statusBar.onRedeemPromo = { [unowned self] in self.redeemPromoCode() }
        shop = ShopPanelController()
        shop.infoProvider = { [unowned self] in self.shopInfo() }
        shop.onBuy = { [unowned self] id in self.buy(id) }
        shop.onRedeem = { [unowned self] in self.redeemPromoCode() }
        statusBar.onChangeLanguage = { [unowned self] lang in self.setLanguage(lang) }
        statusBar.refresh()

        // 右键猫 / 玩具 / 柜子：弹出信息面板
        infoPanel = InfoPanelController()
        infoPanel.infoProvider = { [unowned self] in self.menuInfo(for: self.panelCat) }
        infoPanel.portraitProvider = { [unowned self] in self.panelCat.portrait() }
        infoPanel.onFeed = { [unowned self] in self.room.refill(self.room.bowl) }
        infoPanel.onWater = { [unowned self] in self.room.refill(self.room.fountain) }
        infoPanel.onToggleCabinet = { [unowned self] in self.room.toggleCabinet() }
        infoPanel.onAdopt = { [unowned self] in self.adopt() }
        infoPanel.onRename = { [unowned self] in self.rename(self.panelCat) }
        infoPanel.onScale = { [unowned self] step in self.changeScale(by: step) }
        infoPanel.onToggleHidden = { [unowned self] in self.setUserHidden(!self.save.userHidden) }
        infoPanel.onQuit = { NSApp.terminate(nil) }
        infoPanel.onShop = { [unowned self] anchor in self.openShop(near: anchor) }
        infoPanel.onRedeem = { [unowned self] in self.redeemPromoCode() }
        infoPanel.onSwitchCat = { [unowned self] step in self.switchPanelCat(by: step) }
        room.onRightClick = { [unowned self] rect in self.showPanel(for: self.cats[0], near: rect) }

        loop.start()
        if options.debugCabinet { room.runCabinetDemo() }
        if options.debugTreat { room.treats.runDemo() }
        if options.debugTree { room.runTreeDemo() }
        if options.debugShop { perform(#selector(runShopDemo), with: nil, afterDelay: 4) }

        // 新手教程：只有全新的存档（tutorialDone == false）才自动弹；等猫落地了再出来
        tutorial = TutorialController()
        tutorial.targetFrame = { [unowned self] target in self.tutorialFrame(target) }
        tutorial.onFinish = { [unowned self] in
            self.save.tutorialDone = true
            self.persist()
        }
        if save.tutorialDone == false || options.debugTutorial {
            perform(#selector(startTutorial), with: nil, afterDelay: 2.5)
        }
        if options.debugPanel { perform(#selector(debugShowPanel), with: nil, afterDelay: 3) }
        if options.debugRename { perform(#selector(debugRename), with: nil, afterDelay: 3) }
        if options.debugBreed { perform(#selector(debugBreed), with: nil, afterDelay: 2.5) }
        observeSystemEvents()
        startTimers()
        checkFullscreen()
        persist()
    }

    func applicationWillTerminate(_ notification: Notification) {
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
        cat.favToy = r.favToy.flatMap(ToyKind.init(rawValue:))
        cat.onEvent = { [unowned self, unowned cat] event in self.handle(event, from: cat) }
        cat.onRightClick = { [unowned self, unowned cat] in self.showPanel(for: cat, near: cat.spriteFrame) }
        return cat
    }

    /// 年龄 = 陪伴时钟现在的读数 - 它出生 / 被领养时的读数
    func age(of r: CatRecord) -> Double { max(0, clock.total - r.bornAt) }

    func stage(for r: CatRecord) -> LifeStage {
        options.previewStage ?? LifeStage(companionSeconds: age(of: r))
    }

    func record(of cat: CatController) -> CatRecord? { records.first { $0.id == cat.id } }

    func updateRecord(of cat: CatController, _ change: (inout CatRecord) -> Void) {
        if let i = records.firstIndex(where: { $0.id == cat.id }) { change(&records[i]) }
    }

    func freshName() -> String {
        let used = Set(records.map(\.name))
        let pool = SaveData.localizedNames
        return pool.filter { !used.contains($0) }.randomElement()
            ?? L10n.tr("Cat \(records.count + 1)", "小猫\(records.count + 1)", "小貓\(records.count + 1)")
    }

    /// 领养第二只猫（性别和第一只相反，这样以后能生小猫）
    private func adopt() {
        guard records.count < 2 else { return }
        var r = CatRecord(name: freshName(), coat: .random(), sex: records[0].sex.other)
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
        guard records.count < GameLoop.maxCats else { return }
        let rest: Double = options.debugFast ? 20 : 12 * 3600       // 爸爸妈妈要休息 12 个陪伴小时才能再生
        mother.breedReadyAt = clock.total + rest
        father.breedReadyAt = clock.total + rest
        mother.needs.cheer(0.2)
        father.needs.cheer(0.2)
        var r = CatRecord(name: freshName(), coat: Coat.inherit(mother.coat, father.coat), sex: Bool.random() ? .female : .male)
        r.bornAt = clock.total
        r.parents = [mother.name, father.name]
        r.traits = Trait.inherit(record(of: mother)?.traits ?? [], record(of: father)?.traits ?? [])
        fillPersonality(&r)
        for parent in [mother, father] {
            parent.kidCount += 1
            updateRecord(of: parent) { $0.kids = ($0.kids ?? 0) + 1 }
        }
        addFish(10)
        writeDiary(L10n.tr("\(mother.name) and \(father.name) had a kitten: \(r.name)", "\(mother.name)和\(father.name)生了一只小猫：\(r.name)", "\(mother.name)和\(father.name)生了一隻小貓：\(r.name)"))
        records.append(r)
        let kitten = makeCat(r)
        loop.add(kitten)
        kitten.pos = CGPoint(x: mother.pos.x + 20, y: mother.pos.y + 30)   // 出现在妈妈旁边
        kitten.celebrate()
        Log.debug("🎉 \(mother.name) 和 \(father.name) 生了小猫 \(r.name)\(r.sex.symbol)（\(r.coat.summary)）")
        statusBar.refresh()
        persist()
    }

    /// 还没改过名就能改
    private func canRename(_ r: CatRecord) -> Bool {
        r.renamed != true
    }

    /// 弹出一个输入框给猫改名。每只猫成年之前只能改一次
    private func rename(_ cat: CatController) {
        guard let r = record(of: cat), canRename(r) else { return }
        NSApp.activate(ignoringOtherApps: true)         // 要打字，得先把我们的 App 切到前台
        let alert = NSAlert()
        alert.messageText = L10n.tr("Rename \(r.name)", "给 \(r.name) 改名", "給 \(r.name) 改名")
        alert.informativeText = L10n.tr(
            "Each cat can be renamed once before becoming an adult (up to 12 characters). This cannot be undone.",
            "每只猫在成年之前只能改一次名，最多 8 个字。改了就不能再改了哦。",
            "每隻貓在成年之前只能改一次名，最多 8 個字。改了就不能再改了哦。"
        )
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
        field.stringValue = r.name
        alert.accessoryView = field
        alert.addButton(withTitle: L10n.tr("Rename", "改名", "改名"))
        alert.addButton(withTitle: L10n.tr("Cancel", "取消", "取消"))
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let maxLen = L10n.isEnglish ? 12 : 8
        let name = String(field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxLen))
        guard !name.isEmpty, name != r.name else { return }     // 没填或者没变：不算改过
        Log.debug("\(r.name) 改名叫 \(name)")
        cat.name = name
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
    private func changeScale(by step: Int) {
        let steps = CatCanvas.sizeSteps
        let i = steps.firstIndex(of: CatCanvas.pixelSize) ?? 3
        let j = min(max(i + step, 0), steps.count - 1)
        guard j != i else { return }
        let pct = Int((steps[j] / 3 * 100).rounded())
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L10n.tr("Change Size to \(pct)%?", "要将大小改为 \(pct)% 吗？", "要將大小改為 \(pct)% 嗎？")
        alert.informativeText = L10n.tr(
            "CatNest will restart to apply the new size. Your progress is saved.",
            "更改大小需要重启 CatNest，你的猫咪和存档都会保留。",
            "更改大小需要重啟 CatNest，你的貓咪和存檔都會保留。"
        )
        alert.addButton(withTitle: L10n.tr("Restart", "重启", "重啟"))
        alert.addButton(withTitle: L10n.tr("Cancel", "取消", "取消"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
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
        let slow = Timer(timeInterval: 1.5, target: self, selector: #selector(slowTick), userInfo: nil, repeats: true)
        slow.tolerance = 0.3
        RunLoop.main.add(slow, forMode: .common)

        let saver = Timer(timeInterval: 60, target: self, selector: #selector(persist), userInfo: nil, repeats: true)
        saver.tolerance = 5
        RunLoop.main.add(saver, forMode: .common)
    }

    /// 每 1.5 秒：检查全屏、你有没有回来、有没有猫长大
    @objc private func slowTick() {
        slowTickCount += 1
        if save.hideInFullscreen == true || slowTickCount % 4 == 0 {
            checkFullscreen()
        }
        checkUserReturned()
        gameplayTick()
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
        guard let anyInput = CGEventType(rawValue: ~0) else { return }
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        if idle > (options.debugFast ? 8 : 180) {
            userWasAway = true
        } else if userWasAway && idle < 3 {
            userWasAway = false
            cats.forEach { $0.greet() }
        }
    }

    /// 全屏时猫不躲起来，但那块屏幕上没有 Dock 了 —— 记下来，地形会按"没有 Dock"算
    @objc private func checkFullscreen() {
        let frames = WindowScanner.fullscreenScreens().map(\.frame)
        if frames != Desk.fullscreenFrames {
            Log.debug(frames.isEmpty ? "全屏结束，Dock 回来了" : "检测到全屏 App：这块屏幕没有 Dock 了")
            Desk.fullscreenFrames = frames
        }
        let shouldHide = (save.hideInFullscreen == true) && !frames.isEmpty
        if loop.pausedForFullscreen != shouldHide {
            loop.pausedForFullscreen = shouldHide
        }
    }

    @objc func persist() {
        for cat in cats {
            updateRecord(of: cat) {
                $0.needs = cat.needs
                $0.breedReadyAt = cat.breedReadyAt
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
        }
        save.treats = room?.treats.savedCount
        save.treatDay = room?.treats.day
        if let room { save.unlockedToys = room.unlockedKinds.map(\.rawValue) }
        save.cats = records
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
    @objc private func startTutorial() {
        guard let first = cats.first else { return }
        infoPanel.close()
        if save.userHidden { setUserHidden(false) }         // 猫藏着就没法指给你看了
        tutorial.start(catName: first.name)
        if options.debugTutorial { tutorial.autoAdvance() }
    }

    /// 教程气泡要指的东西现在在哪
    private func tutorialFrame(_ target: TutorialStep.Target) -> CGRect? {
        guard !save.userHidden, let room else { return nil }
        switch target {
        case .cat: return cats.first?.spriteFrame
        case .feeders: return room.bowl.frame.union(room.fountain.frame)
        case .treats: return room.treats.frame
        case .cabinet: return room.cabinet.frame
        case .menuBar: return statusBar.iconFrame
        }
    }

    @objc private func debugShowPanel() {
        showPanel(for: cats[0], near: cats[0].spriteFrame)
    }

    @objc private func debugRename() { rename(cats[0]) }

    @objc private func debugBreed() {
        if records.count < 2 { adopt() }
        Log.debug("[调试] 现在有 \(records.count) 只猫")
    }

    // MARK: - 面板和菜单

    private func showPanel(for cat: CatController, near rect: CGRect) {
        panelCatID = cat.id
        infoPanel.show(near: rect)
    }

    private func setUserHidden(_ hidden: Bool) {
        save.userHidden = hidden
        loop.hiddenByUser = hidden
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

    private func setLanguage(_ language: AppLanguage) {
        L10n.override = language
        save.language = language.rawValue
        statusBar.refresh()
        infoPanel.refreshIfVisible()
        persist()
    }

    private func menuInfo(for cat: CatController) -> MenuInfo {
        let r = record(of: cat) ?? records[0]
        let age = age(of: r)
        let stage = stage(for: r)
        var growth = L10n.tr("Already an adult", "已经是大猫啦", "已經是大貓啦")
        if let next = stage.next, let hours = stage.nextStageHours {
            let rem = Format.duration(max(0, hours * 3600 - age))
            growth = L10n.tr("\(rem) until \(next.displayName)", "再陪 \(rem) 长成\(next.displayName)", "再陪 \(rem) 長成\(next.displayName)")
        }
        if options.previewStage != nil { growth += L10n.tr(" (Preview)", "（预览模式）", "（預覽模式）") }
        if let parents = r.parents, parents.count == 2 {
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
        return MenuInfo(title: "\(r.name) · \(stage.displayName)" + countSuffix,
                        coatLine: L10n.tr("Coat: \(r.coat.summary)", "毛色：\(r.coat.summary)", "毛色：\(r.coat.summary)"),
                        companionLine: L10n.tr("Companion: \(Format.duration(clock.total))", "陪伴时长：\(Format.duration(clock.total))", "陪伴時長：\(Format.duration(clock.total))"),
                        growthLine: growth,
                        fedLine: fed,
                        isHidden: save.userHidden,
                        name: r.name,
                        stageName: stage.displayName,
                        coatSummary: r.coat.summary,
                        companionText: Format.duration(age),
                        growthProgress: progress,
                        feedCount: r.feedCount,
                        cabinetOpen: room?.isCabinetOpen ?? false,
                        fullness: cat.needs.fullness,
                        energy: cat.needs.energy,
                        mood: cat.needs.mood,
                        bondLevel: cat.needs.level,
                        bondLine: cat.needs.nextUnlock.map {
                            L10n.tr("Next: \($0)", "下一级：\($0)", "下一級：\($0)")
                        } ?? L10n.tr("Max bond level reached", "亲密度已经满级啦", "親密度已經滿級啦"),
                        sexSymbol: r.sex.symbol,
                        canAdopt: records.count < 2,
                        canRename: canRename(r),
                        hydration: cat.needs.hydration,
                        foodLevel: room?.bowl.level ?? 0,
                        waterLevel: room?.fountain.level ?? 0,
                        sizePercent: CatCanvas.sizePercent,
                        fish: save.fish ?? 0,
                        nextToyPrice: room?.nextToyPrice,
                        traitLine: traitLine(for: r),
                        diaryLines: diaryLines(),
                        departedLine: departedLine(),
                        treatsMissing: room?.treats.missing ?? 0,
                        treatsCost: (room?.treats.missing ?? 0) * TreatShelf.price,
                        catCount: cats.count,
                        hideInFullscreen: save.hideInFullscreen ?? false)
    }

    // MARK: - 系统事件

    private func observeSystemEvents() {
        // 注意：睡眠、切换桌面这些通知在 NSWorkspace 自己的通知中心里，不在 NotificationCenter.default
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(systemWillSleep), name: NSWorkspace.willSleepNotification, object: nil)
        ws.addObserver(self, selector: #selector(systemDidWake), name: NSWorkspace.didWakeNotification, object: nil)
        ws.addObserver(self, selector: #selector(displaysDidSleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        ws.addObserver(self, selector: #selector(displaysDidWake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        ws.addObserver(self, selector: #selector(spaceOrAppChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        ws.addObserver(self, selector: #selector(spaceOrAppChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    @objc private func systemWillSleep(_ note: Notification) {
        clock.pause()                       // Mac 睡眠：陪伴时长停止计时
        persist()
        Log.debug("Mac 要睡了，暂停计时")
    }

    @objc private func systemDidWake(_ note: Notification) {
        clock.resume()
        Log.debug("Mac 醒了，继续计时")
    }

    @objc private func displaysDidSleep(_ note: Notification) {
        loop.pausedForDisplaySleep = true   // 屏幕黑了就别画了
    }

    @objc private func displaysDidWake(_ note: Notification) {
        loop.pausedForDisplaySleep = false
    }

    @objc private func spaceOrAppChanged(_ note: Notification) {
        checkFullscreen()
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(checkFullscreen), object: nil)
        // 切换桌面有动画，等一会儿再检查一次
        perform(#selector(checkFullscreen), with: nil, afterDelay: 0.7)
    }

    @objc private func screensChanged(_ note: Notification) {
        guard !NSScreen.screens.isEmpty else { return }
        cats.forEach { $0.screensChanged() }
        checkFullscreen()
    }
}
