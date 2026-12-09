#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif

/// 玩法规则：性格、最爱的玩具、小鱼干、玩具解锁、猫日记、跟你的电脑互动。
/// 写成 AppDelegate 的 extension，因为这些都要读写存档。
extension AppDelegate {

    // MARK: - 性格和最爱的玩具

    /// 启动时：给老存档里的猫补上性格、最爱的玩具、"生过几个孩子"
    func prepareGameplay() {
        let needKids = records.contains { $0.kids == nil }
        for i in records.indices {
            fillPersonality(&records[i])
            if needKids {
                // 以前没记"生过几个"：数一数有几只猫的爸妈名单里有它
                let name = records[i].name
                records[i].kids = records.filter { $0.parents?.contains(name) == true }.count
            }
        }
        if save.fish == nil { save.fish = 0 }
        lastKeyCount = SystemInput.keyDownCount()
        launchedAt = Date()
    }

    /// 没有性格 / 最爱玩具的话随机定下来
    func fillPersonality(_ r: inout CatRecord) {
        if (r.traits ?? []).count < 2 { r.traits = Trait.randomPair() }
        if r.quirk == nil { r.quirk = Quirk.allCases.randomElement() }
        if r.favToy == nil { r.favToy = ToyKind.allCases.randomElement()?.rawValue }
    }

    /// 最爱的玩具要玩满 3 次才算"被你发现"
    private func favKnown(_ r: CatRecord) -> Bool { (r.favPlays ?? 0) >= 3 }

    func traitLine(for r: CatRecord) -> String {
        let traits = (r.traits ?? []).map(\.displayName).joined(separator: L10n.isEnglish ? ", " : "、")
        let quirkPart = r.quirk.map { " (\($0.displayName))" } ?? ""
        let fav = favKnown(r) ? (r.favToy.flatMap(ToyKind.init(rawValue:))?.displayName ?? "?") : "？？？"
        return L10n.tr("\(traits)\(quirkPart) · Loves: \(fav)", "性格：\(traits)\(quirkPart) · 最爱：\(fav)", "性格：\(traits)\(quirkPart) · 最愛：\(fav)")
    }

    // MARK: - 小鱼干和解锁

    func addFish(_ n: Int) {
        save.fish = max(0, (save.fish ?? 0) + n)
        infoPanel?.refreshIfVisible()
    }

    static let dayFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt
    }()

    func awardBadge(_ badge: BadgeID) {
        var list = Set(save.unlockedBadges ?? [])
        guard !list.contains(badge.rawValue) else { return }
        list.insert(badge.rawValue)
        save.unlockedBadges = Array(list)
        addFish(badge.rewardFish)
        audioCues.play(.chime)
        writeDiary(L10n.tr("Milestone unlocked: \(badge.title) (+\(badge.rewardFish) fish)", "解锁成就：\(badge.title)（+\(badge.rewardFish) 小鱼干）", "解鎖成就：\(badge.title)（+\(badge.rewardFish) 小魚乾）"))
        persist()
    }

    func completeWish(_ wish: WishKind) {
        let today = Self.dayFormatter.string(from: Date())
        if save.wishDay != today {
            save.wishDay = today
            save.completedWishes = []
        }
        let active = DailyWishPlanner.wishes(forDay: today)
        guard active.contains(wish) else { return }
        var done = Set(save.completedWishes ?? [])
        guard !done.contains(wish.rawValue) else { return }
        done.insert(wish.rawValue)
        save.completedWishes = Array(done)
        addFish(wish.rewardFish)
        writeDiary(L10n.tr("Daily wish fulfilled: \(wish.title) (+\(wish.rewardFish) fish)", "完成每日心愿：\(wish.title)（+\(wish.rewardFish) 小鱼干）", "完成每日心願：\(wish.title)（+\(wish.rewardFish) 小魚乾）"))
        if active.allSatisfy({ done.contains($0.rawValue) }) {
            addFish(DailyWishPlanner.allCompletedBonusFish)
            audioCues.play(.chime)
            cats.forEach { $0.spawnHearts(4) }
            writeDiary(L10n.tr("All daily wishes completed! (+\(DailyWishPlanner.allCompletedBonusFish) bonus fish)", "今日心愿全部完成！（+\(DailyWishPlanner.allCompletedBonusFish) 小鱼干奖励）", "今日心願全部完成！（+\(DailyWishPlanner.allCompletedBonusFish) 小魚乾獎勵）"))
        }
        persist()
    }

    func checkMilestones() {
        if let room {
            if room.unlockedKinds.count >= ToyKind.allCases.count { awardBadge(.toyCollector) }
            if room.tree.pieces >= CatTree.maxPieces { awardBadge(.fullTree) }
        }
        if clock.total >= 100 * 3600 { awardBadge(.hundredHours) }
        if cats.contains(where: { $0.affinities.values.contains(where: { $0 >= 0.5 }) }) {
            awardBadge(.bestFriends)
        }
        let catIDs = Set(cats.map { $0.id.uuidString })
        let dogIDs = Set(dogs.map { $0.id.uuidString })
        if dogs.contains(where: { dog in dog.affinities.contains { catIDs.contains($0.key) && $0.value >= 0.25 } }) {
            awardBadge(.crossSpeciesPals)
        }
        if dogs.contains(where: { $0.learnedTricks.count >= DogTrick.allCases.count }) {
            awardBadge(.trickMaster)
        }
        if dogRecords.contains(where: { (($0.treatsFed ?? 0) + ($0.brushes ?? 0)) >= 5 }) {
            awardBadge(.fluffyPup)
        }
        if dogs.count >= 2 && dogs.contains(where: { dog in dog.affinities.contains { dogIDs.contains($0.key) && $0.key != dog.id.uuidString && $0.value >= 0.2 } }) {
            awardBadge(.packLeader)
        }
        if NSScreen.screens.count > 1, let primary = NSScreen.screens.first?.frame {
            if cats.contains(where: { !primary.insetBy(dx: -2, dy: -2).contains($0.pos) }) {
                awardBadge(.multiScreen)
            }
        }
        let currentBadges = Set(save.unlockedBadges ?? [])
        if currentBadges.subtracting([BadgeID.catpediaMaster.rawValue]).count >= 8 {
            awardBadge(.catpediaMaster)
        }
    }

    private static let diaryTodayFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        return fmt
    }()

    private static let diaryPastFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.dateFormat = "M/d HH:mm"
        return fmt
    }()

    func awardDailyCareBonusIfNeeded() {
        let today = Self.dayFormatter.string(from: Date())
        guard save.dailyBonusDay != today else { return }
        save.dailyBonusDay = today
        addFish(15)
        writeDiary(L10n.tr("Daily care bonus (+15 fish)", "每日互动奖励（+15 小鱼干）", "每日互動獎勵（+15 小魚乾）"))
        cats.forEach { $0.spawnHearts(3) }
        persist()
    }

    /// 你点了一个没解锁的玩具。够就扣小鱼干并返回 true
    func unlock(_ toy: Toy) -> Bool {
        guard let price = room.nextToyPrice else { return false }
        let have = save.fish ?? 0
        guard have >= price else {
            Log.debug("小鱼干不够：\(toy.kind.displayName) 要 \(price)，现在有 \(have)")
            tutorial.showNote(
                title: L10n.tr("Not enough fish treats", "小鱼干不够", "小魚乾不夠"),
                body: L10n.tr("\(toy.kind.displayName) costs \(price) fish treats and you have \(have).\nYou earn them by keeping your cat company, petting it, playing with it and feeding it treats.",
                              "\(toy.kind.displayName)要 \(price) 条小鱼干，现在有 \(have) 条。\n陪着猫、摸它、陪它玩、喂猫条，都能攒小鱼干。",
                              "\(toy.kind.displayName)要 \(price) 條小魚乾，現在有 \(have) 條。\n陪著貓、摸牠、陪牠玩、餵貓條，都能攢小魚乾。"),
                target: .cabinet, button: L10n.tr("OK", "知道了", "知道了"))
            return false
        }
        addFish(-price)
        Log.debug("用 \(price) 条小鱼干解锁了\(toy.kind.displayName)，还剩 \(save.fish ?? 0)")
        writeDiary(L10n.tr("Unlocked a new toy: \(toy.kind.displayName)", "解锁了新玩具：\(toy.kind.displayName)", "解鎖了新玩具：\(toy.kind.displayName)"))
        cats.forEach { $0.celebrate() }
        persist()
        return true
    }

    /// 花小鱼干买 n 根猫条，每根 TreatShelf.price 条。够就扣钱返回 true，不够就弹提示
    @discardableResult
    func buyTreats(_ n: Int) -> Bool {
        guard n > 0 else { return false }
        let price = n * TreatShelf.price
        let have = save.fish ?? 0
        guard have >= price else {
            Log.debug("小鱼干不够买猫条：要 \(price)，现在有 \(have)")
            tutorial.showNote(
                title: L10n.tr("Not enough fish treats", "小鱼干不够", "小魚乾不夠"),
                body: L10n.tr("A cat treat costs \(TreatShelf.price) fish treats and you have \(have).\nThe shelf refills itself with 3 every day at midnight.",
                              "一根猫条要 \(TreatShelf.price) 条小鱼干，现在有 \(have) 条。\n每天半夜架子也会自动补满 3 根。",
                              "一根貓條要 \(TreatShelf.price) 條小魚乾，現在有 \(have) 條。\n每天半夜架子也會自動補滿 3 根。"),
                target: .treats, button: L10n.tr("OK", "知道了", "知道了"))
            return false
        }
        addFish(-price)
        Log.debug("用 \(price) 条小鱼干买了 \(n) 根猫条，还剩 \(save.fish ?? 0)")
        writeDiary(L10n.tr("Bought \(n) cat treat\(n == 1 ? "" : "s") with fish treats", "用小鱼干买了 \(n) 根猫条", "用小魚乾買了 \(n) 根貓條"),
                   key: "buyTreats", every: 600)
        persist()
        return true
    }

    /// 菜单里的"用小鱼干补满猫条"
    func refillTreats() {
        let n = room.treats.missing
        guard n > 0, buyTreats(n) else { return }
        room.treats.restock(n)
        persist()
    }

    // MARK: - 日记

    /// 记一条日记。key + every：同一类事在 every 秒内只记一次（不然"被摸了"会刷屏）
    func writeDiary(_ text: String, key: String? = nil, every: TimeInterval = 0) {
        let now = Date()
        if let key {
            if let last = diaryThrottle[key], now.timeIntervalSince(last) < every { return }
            diaryThrottle[key] = now
        }
        var list = save.diary ?? []
        list.append(DiaryEntry(at: now, text: text))
        if list.count > 80 { list.removeFirst(list.count - 80) }
        save.diary = list
        Log.debug("📔 \(text)")
    }

    /// 菜单里显示的日记：最近 15 条，最新的在最上面
    func diaryLines() -> [String] {
        let cal = Calendar.current
        return (save.diary ?? []).suffix(15).reversed().map { e in
            let fmt = cal.isDateInToday(e.at) ? Self.diaryTodayFormatter : Self.diaryPastFormatter
            return "\(fmt.string(from: e.at))  \(e.text)"
        }
    }

    // MARK: - 猫身上发生的事

    func handle(_ event: CatEvent, from cat: CatController) {
        let n = cat.name
        let hour: TimeInterval = 3600
        switch event {
        case .petted:
            addFish(1)
            awardDailyCareBonusIfNeeded()
            awardBadge(.firstPurr)
            completeWish(.petCat)
            if dogs.isEmpty { completeWish(.pamperPet) }
            audioCues.play(.purr)
            var habits = save.ownerHabits ?? OwnerHabits()
            habits.recordHour(Calendar.current.component(.hour, from: Date()))
            habits.tapCount += 1
            save.ownerHabits = habits
            cat.recentlyPraisedUntil = CACurrentMediaTime() + 8
            writeDiary(L10n.tr("\(n) enjoyed being petted", "\(n)被你摸得很舒服", "\(n)被你摸得很舒服"), key: "pet-\(cat.id)", every: 2 * hour)
        case .played(let kind):
            addFish(2)
            awardDailyCareBonusIfNeeded()
            completeWish(.playToy)
            audioCues.play(.bell)
            cat.lastPlayedToy = kind
            writeDiary(L10n.tr("\(n) played with the \(kind.displayName)", "\(n)玩了\(kind.displayName)", "\(n)玩了\(kind.displayName)"),
                       key: "play-\(cat.id)-\(kind.rawValue)", every: hour / 2)
            guard let r = record(of: cat), r.favToy == kind.rawValue, !favKnown(r) else { break }
            updateRecord(of: cat) { $0.favPlays = ($0.favPlays ?? 0) + 1 }
            if let now = record(of: cat), favKnown(now) {       // 第三次：你发现了它最爱的玩具
                addFish(5)
                cat.celebrate()
                writeDiary(L10n.tr("You found out: \(n)'s favourite toy is the \(kind.displayName)!",
                                   "你发现了：\(n)最爱的玩具是\(kind.displayName)！", "你發現了：\(n)最愛的玩具是\(kind.displayName)！"))
            }
        case .ateTreat:
            addFish(3)
            completeWish(.feedTreat)
            awardBadge(.treatLover)
            writeDiary(L10n.tr("\(n) had a treat and bounced with joy", "\(n)吃了一根猫条，开心得直蹦", "\(n)吃了一根貓條，開心得直蹦"))
        case .handFed:                                     // 不发小鱼干：碗是免费加满的
            writeDiary(L10n.tr("\(n) ate kibble right out of your hand", "\(n)从你手里吃了一撮猫粮", "\(n)從你手裡吃了一撮貓糧"),
                       key: "handfed-\(cat.id)", every: hour)
        case .bondUp(let level):
            addFish(5)
            audioCues.play(.chime)
            writeDiary(L10n.tr("\(n)'s bond with you reached level \(level)", "\(n)和你的亲密度升到了 \(level) 级", "\(n)和你的親密度升到了 \(level) 級"))
        case .gift(let kind):
            writeDiary(L10n.tr("\(n) brought you the \(kind.displayName)", "\(n)把\(kind.displayName)叼来送给你", "\(n)把\(kind.displayName)叼來送給你"),
                       key: "gift-\(cat.id)", every: hour / 2)
        case .nuzzled(let other):
            writeDiary(L10n.tr("\(n) and \(other) nuzzled", "\(n)和\(other)蹭了蹭", "\(n)和\(other)蹭了蹭"), key: "nuzzle", every: hour)
        case .zoomies:
            writeDiary(L10n.tr("\(n) had the zoomies", "\(n)精力太旺，来回疯跑", "\(n)精力太旺，來回瘋跑"), key: "zoom-\(cat.id)", every: hour)
        case .sleptOnWindow:
            awardBadge(.windowAcrobat)
            writeDiary(L10n.tr("\(n) napped on your window", "\(n)在你的窗口上睡着了", "\(n)在你的視窗上睡著了"), key: "win-\(cat.id)", every: hour)
        case .greeted:
            writeDiary(L10n.tr("\(n) ran to greet you", "你回来了，\(n)跑过来迎接", "你回來了，\(n)跑過來迎接"), key: "greet", every: hour / 2)
        case .hid:
            writeDiary(L10n.tr("\(n) got scared and hid", "\(n)被吓了一跳，躲起来了", "\(n)被嚇了一跳，躲起來了"), key: "hid-\(cat.id)", every: hour / 2)
        case .typedAlong:
            addFish(1)
            writeDiary(L10n.tr("\(n) kneaded along while you typed", "\(n)陪你打字，在旁边踩奶", "\(n)陪你打字，在旁邊踩奶"), key: "type", every: hour)
        case .keptCompany:
            writeDiary(L10n.tr("\(n) came to sit with you while you were thinking", "你在发呆，\(n)过来陪着你", "你在發呆，\(n)過來陪著你"), key: "company", every: hour)
        case .treeTop:
            writeDiary(L10n.tr("\(n) climbed to the very top of the cat tree", "\(n)爬到了猫爬架的最顶上，威风凛凛", "\(n)爬到了貓爬架的最頂上，威風凜凜"), key: "top-\(cat.id)", every: hour * 2)
        }
    }

    // MARK: - 每 1.5 秒

    func gameplayTick() {
        let now = CACurrentMediaTime()

        // 1. 陪伴每满 10 分钟，发 1 条小鱼干
        let lastFish = save.fishClock ?? clock.total
        if save.fishClock == nil { save.fishClock = lastFish }
        if clock.total - lastFish >= 600 {
            save.fishClock = lastFish + 600
            addFish(1)
        }
        checkMilestones()
        guard !save.userHidden, !loop.calmMode, !loop.pausedForWorkflow else { return }

        // 2. 你在飞快地打字：连续 6 秒都在敲，就有一只闲着的猫在旁边"踩键盘"
        //    （只读"按键总次数"，不知道你按了什么键，也不需要任何权限）
        let keys = SystemInput.keyDownCount()
        let typed = keys &- lastKeyCount
        lastKeyCount = keys
        typingTicks = typed >= 6 ? typingTicks + 1 : max(0, typingTicks - 1)
        if typingTicks >= 4, Date() >= nextTypeAlongAt, let cat = cats.filter(\.isIdle).randomElement() {
            typingTicks = 0
            nextTypeAlongAt = Date().addingTimeInterval(options.debugFast ? 20 : 300)
            cat.typeAlong(now)
        }

        // 3. 你发呆了一分多钟（还没到"离开"的 3 分钟）：一只猫走到鼠标旁边陪你
        let idle = SystemInput.idleSeconds()
        if idle < 5 {
            idleVisited = false
        } else if idle > 75, idle < 170, !idleVisited, let cat = cats.filter(\.isIdle).randomElement() {
            idleVisited = true
            cat.keepCompany(now)
        }

        // 4. 整点：闲着的猫伸个懒腰
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        if c.minute == 0, c.hour != lastHour {
            lastHour = c.hour ?? -1
            cats.filter(\.isIdle).forEach { $0.hourlyStretch(now) }
        }

    }
}
