import Foundation

/// 请保姆的规则（纯函数，测试直接用）
enum SitterRules {
    static let days = 7
    static let week: TimeInterval = 7 * 24 * 3600
    /// 大动物（狗、老虎）和小动物（猫、蛇、小鸟、仓鼠）请一次要多少小鱼干
    static func price(big: Bool) -> Int { big ? 100 : 50 }

    /// 比这还饿（渴）就喂；喂到多饱
    static let feedBelow = 0.5
    static let feedTo = 0.95
    static func fed(_ level: Double) -> Double { level < feedBelow ? feedTo : level }

    /// 现在请（或者续），照顾到什么时候：还没到期的接着往后加 7 天
    static func extended(_ until: Date?, now: Date) -> Date { max(until ?? now, now).addingTimeInterval(week) }

    /// 还剩几天（不满一天算一天）；没有保姆 = nil
    static func daysLeft(_ until: Date?, now: Date) -> Int? {
        guard let until, until > now else { return nil }
        return Int((until.timeIntervalSince(now) / 86400).rounded(.up))
    }
}

/// 保姆：花小鱼干请一位，7 天里帮你喂这只宠物（猫还会帮忙加水）。随时可以请，也可以提前续
extension AppDelegate {
    /// 能请保姆照顾的：你自己的宠物（流浪猫和做客的狗不算）
    private var sitterPets: [any PlayGuest] {
        room.playGuests.filter { g in
            if let cat = g as? CatController { return ownCats.contains { $0 === cat } && !cat.isLeaving }
            if let dog = g as? Dog { return !dog.isVisitor }
            return true
        }
    }

    private func sitterPrice(_ g: any PlayGuest) -> Int { SitterRules.price(big: g is Dog || g is Tiger) }

    private func sitterName(_ g: any PlayGuest) -> String {
        if let c = g as? CatController { return c.name }
        if let d = g as? Dog { return d.name }
        if let t = g as? Tiger { return t.name }
        if let s = g as? Snake { return s.name }
        return (g as? Critter)?.name ?? ""
    }

    func hasSitter(_ id: UUID) -> Bool {
        SitterRules.daysLeft(save.sitters?[id.uuidString], now: Date()) != nil
    }

    // MARK: - 菜单

    func sitterMenuAction() -> MenuAction? {
        let pets = sitterPets, now = Date(), fish = save.fish ?? 0
        guard !awaitingStarter, !pets.isEmpty else { return nil }
        var list: [MenuAction] = [.note(L10n.tr("Feeds a pet for \(SitterRules.days) days", "帮你喂 \(SitterRules.days) 天", "幫你餵 \(SitterRules.days) 天"))]
        let free = pets.filter { !hasSitter($0.guestID) }
        if free.count > 1 {
            let total = free.reduce(0) { $0 + sitterPrice($1) }
            list.append(MenuAction(title: L10n.tr("Everyone (\(total) fish)", "全部都请（\(total) 条）", "全部都請（\(total) 條）"),
                                   enabled: fish >= total) { [unowned self] in self.hireSitter(for: free.map(\.guestID)) })
        }
        list.append(.separator)
        for g in pets {
            let name = sitterName(g), price = sitterPrice(g), id = g.guestID
            let left = SitterRules.daysLeft(save.sitters?[id.uuidString], now: now)
            let title = left.map { L10n.tr("\(name): \($0) day\($0 == 1 ? "" : "s") left, extend (\(price) fish)",
                                           "\(name)：还剩 \($0) 天，续 \(SitterRules.days) 天（\(price) 条）",
                                           "\(name)：還剩 \($0) 天，續 \(SitterRules.days) 天（\(price) 條）") }
                ?? L10n.tr("\(name) (\(price) fish)", "\(name)（\(price) 条）", "\(name)（\(price) 條）")
            list.append(MenuAction(title: title, checked: left != nil, enabled: fish >= price) { [unowned self] in self.hireSitter(for: [id]) })
        }
        return .group(L10n.tr("Pet Sitter", "请保姆照顾", "請保姆照顧"), "person.crop.circle", list)
    }

    /// 问一句再扣小鱼干，马上喂第一顿
    private func hireSitter(for ids: [UUID]) {
        let ask = sitterPets.filter { ids.contains($0.guestID) }
        let cost = ask.reduce(0) { $0 + sitterPrice($1) }
        guard !ask.isEmpty, (save.fish ?? 0) >= cost else { return }
        let names = ask.map(sitterName).joined(separator: L10n.isEnglish ? ", " : "、")
        guard confirm(title: L10n.tr("Hire a pet sitter?", "请保姆照顾？", "請保姆照顧？"),
                      message: L10n.tr("The sitter keeps \(names) fed for \(SitterRules.days) days. It costs \(cost) fish treats.",
                                       "保姆会帮你喂\(names)，一共 \(SitterRules.days) 天，要 \(cost) 条小鱼干。",
                                       "保姆會幫你餵\(names)，一共 \(SitterRules.days) 天，要 \(cost) 條小魚乾。"),
                      ok: L10n.tr("Hire", "请", "請"), cancel: L10n.tr("Cancel", "取消", "取消")) else { return }
        // 对话框开着的时候宠物和小鱼干可能变了，再看一次
        let pets = sitterPets.filter { ids.contains($0.guestID) }
        let total = pets.reduce(0) { $0 + sitterPrice($1) }
        guard !pets.isEmpty, total <= cost, (save.fish ?? 0) >= total else { return }
        addFish(-total)
        var sitters = save.sitters ?? [:]
        for g in pets { sitters[g.guestID.uuidString] = SitterRules.extended(sitters[g.guestID.uuidString], now: Date()) }
        save.sitters = sitters
        writeDiary(L10n.tr("Hired a pet sitter for \(names)", "请了保姆照顾\(names)", "請了保姆照顧\(names)"))
        sitterTick()
        statusBar.refresh()
        persist()
        room.requestFrame()
    }

    // MARK: - 喂

    /// 每 1.5 秒来一次：请了保姆的宠物饿了就喂饱；到期的、已经不在家的划掉
    func sitterTick() {
        guard let sitters = save.sitters else { return }
        let now = Date(), pets = sitterPets
        for g in pets {
            guard let until = sitters[g.guestID.uuidString] else { continue }
            let name = sitterName(g)
            guard until > now else {
                writeDiary(L10n.tr("The pet sitter's week with \(name) is over", "保姆照顾\(name)的时间到了", "保姆照顧\(name)的時間到了"))
                save.sitters?[g.guestID.uuidString] = nil
                continue
            }
            if sitterFeeds(g) {
                writeDiary(L10n.tr("The pet sitter fed \(name)", "保姆喂了\(name)", "保姆餵了\(name)"),
                           key: "sitter-\(g.guestID)", every: 6 * 3600)
            }
        }
        // 过期很久、宠物也不在了的记录
        save.sitters = save.sitters?.filter { $0.value > now }
        if save.sitters?.isEmpty == true { save.sitters = nil }
    }

    /// 真的喂了（之前饿了 / 渴了）返回 true
    private func sitterFeeds(_ g: any PlayGuest) -> Bool {
        func top(_ level: inout Double) -> Bool {
            let after = SitterRules.fed(level)
            defer { level = after }
            return after != level
        }
        if let c = g as? CatController {
            let ate = top(&c.needs.fullness), drank = top(&c.needs.hydration)
            return ate || drank
        }
        if let d = g as? Dog { return top(&d.needs.fullness) }
        if let t = g as? Tiger { return top(&t.fullness) }
        if let s = g as? Snake { return top(&s.fullness) }
        if let c = g as? Critter { return top(&c.fullness) }
        return false
    }
}
