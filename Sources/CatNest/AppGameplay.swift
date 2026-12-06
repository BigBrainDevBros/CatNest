import AppKit
import QuartzCore

/// 玩法规则：性格、最爱的玩具、小鱼干、玩具解锁、猫日记、跟你的电脑互动、去喵星。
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
        lastKeyCount = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
        launchedAt = Date()
    }

    /// 没有性格 / 最爱玩具的话随机定下来
    func fillPersonality(_ r: inout CatRecord) {
        if (r.traits ?? []).count < 2 { r.traits = Trait.randomPair() }
        if r.favToy == nil { r.favToy = ToyKind.allCases.randomElement()?.rawValue }
    }

    /// 最爱的玩具要玩满 3 次才算"被你发现"
    private func favKnown(_ r: CatRecord) -> Bool { (r.favPlays ?? 0) >= 3 }

    func traitLine(for r: CatRecord) -> String {
        let traits = (r.traits ?? []).map(\.displayName).joined(separator: L10n.isEnglish ? ", " : "、")
        let fav = favKnown(r) ? (r.favToy.flatMap(ToyKind.init(rawValue:))?.displayName ?? "?") : "？？？"
        return L10n.tr("\(traits) · Loves: \(fav)", "性格：\(traits) · 最爱：\(fav)", "性格：\(traits) · 最愛：\(fav)")
    }

    // MARK: - 小鱼干和解锁

    func addFish(_ n: Int) {
        save.fish = max(0, (save.fish ?? 0) + n)
        infoPanel?.refreshIfVisible()
    }

    private static let dayFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt
    }()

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

    func departedLine() -> String? {
        guard let gone = save.departed, !gone.isEmpty else { return nil }
        let names = gone.map(\.name).joined(separator: L10n.isEnglish ? ", " : "、")
        return L10n.tr("On Planet Meow: \(names)", "在喵星：\(names)", "在喵星：\(names)")
    }

    // MARK: - 猫身上发生的事

    func handle(_ event: CatEvent, from cat: CatController) {
        let n = cat.name
        let hour: TimeInterval = 3600
        switch event {
        case .petted:
            addFish(1)
            awardDailyCareBonusIfNeeded()
            writeDiary(L10n.tr("\(n) enjoyed being petted", "\(n)被你摸得很舒服", "\(n)被你摸得很舒服"), key: "pet-\(cat.id)", every: 2 * hour)
        case .played(let kind):
            addFish(2)
            awardDailyCareBonusIfNeeded()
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
            writeDiary(L10n.tr("\(n) had a treat and bounced with joy", "\(n)吃了一根猫条，开心得直蹦", "\(n)吃了一根貓條，開心得直蹦"))
        case .bondUp(let level):
            addFish(5)
            writeDiary(L10n.tr("\(n)'s bond with you reached level \(level)", "\(n)和你的亲密度升到了 \(level) 级", "\(n)和你的親密度升到了 \(level) 級"))
        case .gift(let kind):
            writeDiary(L10n.tr("\(n) brought you the \(kind.displayName)", "\(n)把\(kind.displayName)叼来送给你", "\(n)把\(kind.displayName)叼來送給你"),
                       key: "gift-\(cat.id)", every: hour / 2)
        case .nuzzled(let other):
            writeDiary(L10n.tr("\(n) and \(other) nuzzled", "\(n)和\(other)蹭了蹭", "\(n)和\(other)蹭了蹭"), key: "nuzzle", every: hour)
        case .zoomies:
            writeDiary(L10n.tr("\(n) had the zoomies", "\(n)精力太旺，来回疯跑", "\(n)精力太旺，來回瘋跑"), key: "zoom-\(cat.id)", every: hour)
        case .sleptOnWindow:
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
        guard !save.userHidden else { return }

        // 2. 你在飞快地打字：连续 6 秒都在敲，就有一只闲着的猫在旁边"踩键盘"
        //    （只读"按键总次数"，不知道你按了什么键，也不需要任何权限）
        let keys = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
        let typed = keys &- lastKeyCount
        lastKeyCount = keys
        typingTicks = typed >= 6 ? typingTicks + 1 : max(0, typingTicks - 1)
        if typingTicks >= 4, Date() >= nextTypeAlongAt, let cat = cats.filter(\.isIdle).randomElement() {
            typingTicks = 0
            nextTypeAlongAt = Date().addingTimeInterval(options.debugFast ? 20 : 300)
            cat.typeAlong(now)
        }

        // 3. 你发呆了一分多钟（还没到"离开"的 3 分钟）：一只猫走到鼠标旁边陪你
        if let anyInput = CGEventType(rawValue: ~0) {
            let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
            if idle < 5 {
                idleVisited = false
            } else if idle > 75, idle < 170, !idleVisited, let cat = cats.filter(\.isIdle).randomElement() {
                idleVisited = true
                cat.keepCompany(now)
            }
        }

        // 4. 整点：闲着的猫伸个懒腰
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        if c.minute == 0, c.hour != lastHour {
            lastHour = c.hour ?? -1
            cats.filter(\.isIdle).forEach { $0.hourlyStretch(now) }
        }

        departureTick()
    }

    // MARK: - 去喵星

    /// 一只猫够不够条件去喵星：真的成年了、生过孩子、而且家里不止它一只
    private func mayDepart(_ r: CatRecord) -> Bool {
        records.count >= 2 && (r.kids ?? 0) > 0 && LifeStage(companionSeconds: age(of: r)) == .adult
    }

    /// 每陪伴 1 小时掷一次骰子。年龄（陪伴小时数）越大概率越高：
    /// 120 小时以前不会走；之后从 0.5% 慢慢涨，最高每小时 4%。
    private func departChance(_ r: CatRecord) -> Double {
        let hours = age(of: r) / 3600
        guard hours >= 120 else { return 0 }
        return min(0.04, 0.005 + (hours - 120) / 2500)
    }

    /// 主人是不是就在电脑前：最近 10 秒内有过鼠标或键盘操作（只读"多久没动"，不需要权限）
    private var ownerIsHere: Bool {
        guard let anyInput = CGEventType(rawValue: ~0) else { return true }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput) < 10
    }

    private func departureTick() {
        guard room.departure == nil, !tutorial.isVisible else { return }

        // 已经决定要走的：等它不在空中、没被拎着的时候开始
        if let id = pendingDeparture {
            guard let cat = cats.first(where: { $0.id == id }) else {
                pendingDeparture = nil
                return
            }
            switch cat.activity {
            case .dragged, .airborne, .crouching: return
            default: break
            }
            // 只在主人就在电脑前的时候才走：最近 10 秒动过鼠标或键盘，而且这只猫正显示在屏幕上。
            // 你不在的时候它会一直等着，等你回来再跟你告别（--debug-depart 测试时不用等）
            if !options.debugDepart {
                guard cat.isShowing, ownerIsHere else {
                    if !departureWaitLogged {
                        departureWaitLogged = true
                        Log.debug("\(cat.name) 想去喵星，但主人不在，先等着")
                    }
                    return
                }
            }
            options.debugDepart = false
            departureWaitLogged = false
            pendingDeparture = nil
            startDeparture(of: cat)
            return
        }

        if options.debugDepart {                    // 测试：启动 6 秒后，挑一只有孩子的（没有就最后一只）
            guard Date().timeIntervalSince(launchedAt) > 6, records.count >= 2 else { return }
            let r = records.first { ($0.kids ?? 0) > 0 } ?? records[records.count - 1]
            pendingDeparture = r.id
            return
        }

        let next = save.departCheckAt ?? (clock.total + 3600)
        if save.departCheckAt == nil { save.departCheckAt = next }
        guard clock.total >= next else { return }
        save.departCheckAt = clock.total + 3600
        // 一天最多走一只
        if let last = save.departed?.last, Calendar.current.isDateInToday(last.leftAt) { return }
        for r in records where mayDepart(r) {
            let p = departChance(r)
            Log.debug(String(format: "喵星骰子：%@ %.1f%%", r.name, p * 100))
            if Double.random(in: 0..<1) < p {
                pendingDeparture = r.id
                return
            }
        }
    }

    private func startDeparture(of cat: CatController) {
        infoPanel.close()
        let d = Departure(cat: cat, room: room, now: CACurrentMediaTime())
        d.onDone = { [unowned self, unowned cat] in self.finishDeparture(cat) }
        room.departure = d
        loop.requestFrame()
    }

    /// 动画播完了：从家里除名，记进"在喵星"的名单，写日记，给你留一张纸条
    private func finishDeparture(_ cat: CatController) {
        room.departure = nil
        guard let r = record(of: cat) else { return }
        let hours = age(of: r) / 3600
        loop.remove(cat)
        records.removeAll { $0.id == cat.id }
        if panelCatID == cat.id { panelCatID = nil }
        save.departed = (save.departed ?? []) + [DepartedCat(name: r.name, sex: r.sex, coat: r.coat, hours: hours, leftAt: Date())]
        let h = Int(hours.rounded())
        writeDiary(L10n.tr("\(r.name) left for Planet Meow after \(h) hours with you",
                           "\(r.name)去喵星了。它陪了你 \(h) 小时", "\(r.name)去喵星了。牠陪了你 \(h) 小時"))
        Log.debug("\(r.name) 去喵星了，家里还有 \(records.count) 只猫")
        // 它的孩子（还在家里的）
        let kids = records.filter { $0.parents?.contains(r.name) == true }.map(\.name)
        let sep = L10n.isEnglish ? ", " : "、"
        let kidsLine = kids.isEmpty ? "" : L10n.tr("\nIts kitten \(kids.joined(separator: sep)) is still here with you.",
                                                   "\n它的孩子\(kids.joined(separator: sep))还在这里陪你。",
                                                   "\n牠的孩子\(kids.joined(separator: sep))還在這裡陪你。")
        tutorial.showNote(
            title: L10n.tr("\(r.name) went to Planet Meow", "\(r.name)去喵星了", "\(r.name)去喵星了"),
            body: L10n.tr("It kept you company for \(h) hours. Grown-up cats who have raised kittens sometimes set off for Planet Meow, where they live happily.",
                          "它陪了你 \(h) 小时。长大了、有了孩子的猫，有时会出发去喵星，在那里过得很好。",
                          "牠陪了你 \(h) 小時。長大了、有了孩子的貓，有時會出發去喵星，在那裡過得很好。") + kidsLine,
            target: .cat, button: L10n.tr("Goodbye", "再见啦", "再見啦"))
        statusBar.refresh()
        persist()
    }
}
