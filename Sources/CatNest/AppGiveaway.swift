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

/// 送走的宠物回来做客（一次只来一只，猫或狗）
struct PetVisit {
    let petID: UUID
    var cat: CatController? = nil
    var dog: Dog? = nil
    var catRecord: CatRecord? = nil     // 猫的临时档案：不进 records，也不存进 save.cats
    var dogRecord: DogRecord? = nil     // 狗的临时档案：不进 dogRecords，也不存进 save.dogs
    var leaveAt: Double                 // 陪伴时钟走到这里就要回新家了
    var leavingSince: Double? = nil     // 开始往外走的时刻（陪伴时钟）
}

/// 刚送走、正往外走的猫（走到头就消失）
struct DepartingCat {
    let cat: CatController
    let record: CatRecord
    let since: Double                   // 开始走的时刻（陪伴时钟）
}

/// 送人功能用到的状态（AppDelegate 里只放这一个变量）
struct GiveawayState {
    var visit: PetVisit?
    var departing: [DepartingCat] = []
    var debugPrimed = false             // --debug-giveaway：启动时把回访时间提前过了没有
}

/// 送人：把猫或狗送给一个好人家。它不会忘了你，每过几天会回来看你一次，
/// 待二三十分钟再回去。它回来的时候，右键它可以把它接回家。
extension AppDelegate {

    /// 启动时把面板上的按钮接好（AppDelegate 里调用一次）
    func setupGiveaway() {
        infoPanel.onGiveAway = { [unowned self] in
            if let cat = self.panelCat { self.giveAwayCat(cat) }
        }
        infoPanel.onTakeBack = { [unowned self] in self.takeBackVisitor() }
        dogPanel.onGiveAway = { [unowned self] in
            if let dog = self.panelDog { self.giveAwayDog(dog) }
        }
        dogPanel.onTakeBack = { [unowned self] in self.takeBackVisitor() }
    }

    // MARK: - 送猫

    /// 这只猫是不是回来做客的那只
    func isVisitingPet(_ cat: CatController) -> Bool {
        giveaway.visit?.cat === cat
    }

    func giveAwayCat(_ cat: CatController) {
        let block = GiveAwayRules.catBlock(isStray: cat.isStray, isVisitor: isVisitingPet(cat), residentCats: records.count,
                                           otherPets: residentPetCount - records.count)
        guard block == nil, let r0 = records.first(where: { $0.id == cat.id }) else { return }
        let n = r0.name
        infoPanel.close()
        guard confirm(
            title: L10n.tr("Give \(n) to a new home?", "要把\(n)送给新家吗？", "要把\(n)送給新家嗎？"),
            message: L10n.tr(
                "\(n) will go live with a kind new family, and will come back to visit you every few days.\nThis can't be undone, but whenever \(n) visits you can bring it back home.",
                "\(n)会搬去一个好人家生活，每过几天会回来看看你。\n送走以后不能撤销，不过它回来做客的时候，你随时可以把它接回家。",
                "\(n)會搬去一個好人家生活，每過幾天會回來看看你。\n送走以後不能撤銷，不過牠回來做客的時候，你隨時可以把牠接回家。"),
            ok: L10n.tr("Give Away", "送给新家", "送給新家"),
            cancel: L10n.tr("Keep", "再想想", "再想想"), safeDefault: true) else { return }
        // 确认框开着的时候情况可能变了，再查一遍
        guard residentPetCount > 1, let i = records.firstIndex(where: { $0.id == cat.id }) else { return }   // 最后一只宠物不送
        var r = records[i]
        r.needs = cat.needs
        r.affinities = cat.affinities
        r.breedReadyAt = cat.breedReadyAt
        records.remove(at: i)
        addGivenPet(GivenPet(kind: .cat, cat: r, givenAt: Date(), nextVisitAt: nextGivenVisit()))
        if panelCatID == cat.id { panelCatID = nil }
        // 它慢慢走出去（和流浪猫回家一样），走到头再消失
        cat.breedReadyAt = .greatestFiniteMagnitude         // 要走了，不再生小猫
        cat.onRightClick = nil                              // 要走了，右键不再弹面板
        cat.spawnHearts(4)
        startWalkingOff(cat)
        giveaway.departing.append(DepartingCat(cat: cat, record: r, since: clock.total))
        writeDiary(L10n.tr("\(n) moved to a new home. It will come back to visit", "\(n)搬去了新家，过几天会回来看你", "\(n)搬去了新家，過幾天會回來看你"))
        Log.debug("把猫 \(n) 送给了新家")
        announceGivenAway(n)
        statusBar.refresh()
        persist()
    }

    /// 送走的猫一只只往外走，走到头就收起来
    private func tickDeparting(_ now: Double) {
        guard !giveaway.departing.isEmpty else { return }
        var still: [DepartingCat] = []
        for d in giveaway.departing {
            if walkOffStep(d.cat, since: d.since, now: now) {
                removeCatFromDesk(d.cat)
            } else {
                still.append(d)
            }
        }
        giveaway.departing = still
    }

    /// 把一只猫从桌面上拿掉（关窗口、退出循环）
    private func removeCatFromDesk(_ cat: CatController) {
        cat.dropPlans()
        cat.cleanupPlay()
        loop.remove(cat)
        cat.dismiss()
        if panelCatID == cat.id {
            infoPanel.close()
            panelCatID = nil
        }
    }

    // MARK: - 送狗

    func giveAwayDog(_ dog: Dog) {
        guard GiveAwayRules.dogBlock(isVisitor: dog.isVisitor, isOut: dog.isOut, residentPets: residentPetCount) == nil,
              dogRecords.contains(where: { $0.id == dog.id }) else { return }
        let n = dog.name
        dogPanel.close()
        guard confirm(
            title: L10n.tr("Give \(n) to a new home?", "要把\(n)送给新家吗？", "要把\(n)送給新家嗎？"),
            message: L10n.tr(
                "\(n) will go live with a kind new family, and will come back to visit you every few days.\nThis can't be undone, but whenever \(n) visits you can bring it back home.",
                "\(n)会搬去一个好人家生活，每过几天会回来看看你。\n送走以后不能撤销，不过它回来做客的时候，你随时可以把它接回家。",
                "\(n)會搬去一個好人家生活，每過幾天會回來看看你。\n送走以後不能撤銷，不過牠回來做客的時候，你隨時可以把牠接回家。"),
            ok: L10n.tr("Give Away", "送给新家", "送給新家"),
            cancel: L10n.tr("Keep", "再想想", "再想想"), safeDefault: true) else { return }
        guard !dog.isOut, residentPetCount > 1 else { return }     // 刚好出门散步了 / 只剩它一只：先不送
        syncDogRecords()                                    // 先把它现在的状态记下来
        guard let i = dogRecords.firstIndex(where: { $0.id == dog.id }) else { return }
        let r = dogRecords[i]
        dogRecords.remove(at: i)
        addGivenPet(GivenPet(kind: .dog, dog: r, givenAt: Date(), nextVisitAt: nextGivenVisit()))
        if panelDogID == dog.id { panelDogID = nil }
        dog.onClick = nil
        dog.onRightClick = nil
        dog.spawnHearts(6)                                  // 冒一串爱心，然后不见
        after(1.6) { [weak self] in self?.removeDogFromDesk(dog) }
        writeDiary(L10n.tr("\(n) moved to a new home. It will come back to visit", "\(n)搬去了新家，过几天会回来看你", "\(n)搬去了新家，過幾天會回來看你"))
        Log.debug("把狗 \(n) 送给了新家")
        announceGivenAway(n)
        statusBar.refresh()
        persist()
    }

    /// 把一只狗从桌面上拿掉，它的小窗口也收起来
    private func removeDogFromDesk(_ dog: Dog) {
        room.dogs.removeAll { $0 === dog }
        dog.removeFromDesk()                // 先从狗窝出来、放下嘴里的玩具，再收起窗口
        dog.isOut = true
        if panelDogID == dog.id {
            dogPanel.close()
            panelDogID = nil
        }
        room.requestFrame()
    }

    // MARK: - 存档

    private func nextGivenVisit() -> Date {
        GiveAwayRules.nextVisit(after: Date(), debug: options.debugGiveaway)
    }

    private func addGivenPet(_ pet: GivenPet) {
        var list = save.givenAway ?? []
        list.append(pet)
        save.givenAway = list
    }

    /// 存档时调用：正在做客的那只，这次的变化（心情、饱食、和谁要好……）写回它的记录
    func syncGivenPets() {
        guard let v = giveaway.visit, var list = save.givenAway,
              let i = list.firstIndex(where: { $0.petID == v.petID }) else { return }
        if let cat = v.cat, var r = v.catRecord {
            let keepBreed = list[i].cat?.breedReadyAt ?? 0
            r.needs = cat.needs
            r.affinities = cat.affinities
            r.breedReadyAt = keepBreed                      // 做客时临时不生小猫，这个数不写回去
            list[i].cat = r
        }
        if let dog = v.dog, var r = v.dogRecord {
            fillDogRecord(&r, from: dog)
            list[i].dog = r
        }
        save.givenAway = list
    }

    /// 找做客的猫 / 正在走的猫的记录（record(of:) 用）
    func giveawayRecord(of cat: CatController) -> CatRecord? {
        if let v = giveaway.visit, v.cat === cat { return v.catRecord }
        return giveaway.departing.first { $0.cat === cat }?.record
    }

    /// 做客的猫吃了饭之类的：改它的临时记录（updateRecord 用）
    func updateVisitorRecord(of cat: CatController, _ change: (inout CatRecord) -> Void) {
        guard giveaway.visit?.cat === cat, var r = giveaway.visit?.catRecord else { return }
        change(&r)
        giveaway.visit?.catRecord = r
    }

    /// 起名字时别和送走的宠物重名
    var givenNames: [String] { (save.givenAway ?? []).map(\.name) }

    // MARK: - 回来做客

    /// 每 1.5 秒看一次（slowTick 里调用）
    func giveawayTick() {
        let now = clock.total
        tickDeparting(now)
        if giveaway.visit != nil {
            tickPetVisit(now)
            return
        }
        guard var list = save.givenAway, !list.isEmpty else { return }
        if options.debugGiveaway && !giveaway.debugPrimed {
            giveaway.debugPrimed = true
            list = GiveAwayRules.debugPrimed(list, launchedAt: launchedAt)
            save.givenAway = list
        }
        let busy = stray != nil || !giveaway.departing.isEmpty || focusSession.isActive
        guard GiveAwayRules.canStartVisit(running: loop.isRunning, hidden: save.userHidden,
                                          normalContext: workflowContext == .normal, otherVisit: busy) else { return }
        guard let i = GiveAwayRules.nextDueIndex(list, now: Date()) else { return }
        startPetVisit(at: i)
    }

    private func startPetVisit(at i: Int) {
        guard var list = save.givenAway, list.indices.contains(i) else { return }
        guard let id = list[i].petID else {
            list.remove(at: i)                              // 坏掉的记录（没有猫也没有狗）：丢掉
            save.givenAway = list
            return
        }
        // 万一它还在桌面上（不该发生）：这次先不来
        if cats.contains(where: { $0.id == id }) || dogs.contains(where: { $0.id == id }) { return }
        let now = Date()
        list[i].lastVisitAt = now
        list[i].nextVisitAt = nextGivenVisit()              // 先排好下一次（中途退出 App 也不会马上又来）
        save.givenAway = list
        let stay = GiveAwayRules.stay(debug: options.debugGiveaway)
        let entry = list[i]
        switch entry.kind {
        case .cat:
            guard let r = entry.cat else { return }
            let cat = makeCat(r)
            cat.breedReadyAt = .greatestFiniteMagnitude     // 回来做客，不生小猫
            giveaway.visit = PetVisit(petID: id, cat: cat, catRecord: r, leaveAt: clock.total + stay)
            loop.add(cat)
        case .dog:
            guard let r = entry.dog else { return }
            let dog = makeDog(r)
            dog.isVisitor = true
            giveaway.visit = PetVisit(petID: id, dog: dog, dogRecord: r, leaveAt: clock.total + stay)
            room.dogs.append(dog)
            room.requestFrame()
        }
        let n = entry.name
        writeDiary(L10n.tr("\(n) came back from its new home to visit", "\(n)从新家回来看你了", "\(n)從新家回來看你了"))
        Log.debug("\(n) 回来做客，待 \(Int(stay)) 秒")
        after(2.5) { [weak self] in self?.announceVisit() }
        statusBar.refresh()
        persist()
    }

    /// 到点了：猫往外走，狗冒爱心后不见
    private func tickPetVisit(_ now: Double) {
        guard let v = giveaway.visit else { return }
        if let cat = v.cat {
            guard let since = v.leavingSince else {
                guard now >= v.leaveAt, cat.activity != .dragged else { return }
                giveaway.visit?.leavingSince = now
                startWalkingOff(cat)
                return
            }
            if walkOffStep(cat, since: since, now: now) { finishPetVisit() }
        } else if let dog = v.dog {
            guard let since = v.leavingSince else {
                guard now >= v.leaveAt else { return }
                giveaway.visit?.leavingSince = now
                dog.spawnHearts(6)
                return
            }
            if now - since >= 1.4 { finishPetVisit() }
        }
    }

    /// 做客结束，回新家去了
    func finishPetVisit() {
        guard let v = giveaway.visit else { return }
        syncGivenPets()                                     // 这次做客的变化写回它的记录
        giveaway.visit = nil
        var name = ""
        if var list = save.givenAway, let i = list.firstIndex(where: { $0.petID == v.petID }) {
            list[i].visits += 1
            list[i].nextVisitAt = nextGivenVisit()
            name = list[i].name
            save.givenAway = list
        }
        if let cat = v.cat { removeCatFromDesk(cat) }
        if let dog = v.dog { removeDogFromDesk(dog) }
        writeDiary(L10n.tr("\(name) went back to its new home. See you in a few days", "\(name)回新家去了，过几天再来", "\(name)回新家去了，過幾天再來"))
        Log.debug("\(name) 回新家了")
        statusBar.refresh()
        persist()
    }

    /// 接回家：做客的它重新成为你家的一员
    func takeBackVisitor() {
        guard let v = giveaway.visit else { return }
        if v.dog != nil && !hasRoom(forCat: false) { return }      // 狗满 4 只了，先不接
        syncGivenPets()
        guard var list = save.givenAway, let i = list.firstIndex(where: { $0.petID == v.petID }) else { return }
        let entry = list[i]
        if let cat = v.cat, let r = entry.cat {
            cat.breedReadyAt = r.breedReadyAt
            cat.isLeaving = false
            records.append(r)
            cat.celebrate()
        } else if let dog = v.dog, let r = entry.dog {
            dog.isVisitor = false
            dogRecords.append(r)
            dog.spawnHearts(6)
        } else {
            return
        }
        list.remove(at: i)
        save.givenAway = list
        giveaway.visit = nil
        let n = entry.name
        writeDiary(L10n.tr("You brought \(n) back home. Welcome back!", "你把\(n)接回家了，欢迎回来", "你把\(n)接回家了，歡迎回來"))
        Log.debug("把 \(n) 接回家了")
        infoPanel.refreshIfVisible()
        if dogPanel.isVisible { dogPanel.refresh() }
        statusBar.refresh()
        persist()
        room.requestFrame()
    }

    // MARK: - 气泡和面板上的字

    /// 气泡要指的地方：做客的它 / 正在走的猫；都没有就摆在屏幕下方
    var giveawayNoteFrame: CGRect? {
        if let v = giveaway.visit {
            if let cat = v.cat { return cat.spriteFrame }
            if let dog = v.dog { return dog.spriteFrame }
        }
        return giveaway.departing.last?.cat.spriteFrame
    }

    private func announceGivenAway(_ n: String) {
        guard !save.userHidden else { return }
        tutorial.showNote(
            title: L10n.tr("\(n) moved to a new home", "\(n)搬去新家啦", "\(n)搬去新家囉"),
            body: L10n.tr("\(n) will come back to visit you every few days. When it does, right-click it to say hi, or to bring it back home.",
                          "\(n)每过几天会回来看看你。它回来的时候，右键它可以打个招呼，也可以把它接回家。",
                          "\(n)每過幾天會回來看看你。牠回來的時候，右鍵牠可以打個招呼，也可以把牠接回家。"),
            target: .visitor,
            button: L10n.tr("OK", "好的", "好的"))
    }

    private func announceVisit() {
        guard let v = giveaway.visit, !save.userHidden else { return }
        let n = v.catRecord?.name ?? v.dogRecord?.name ?? ""
        tutorial.showNote(
            title: L10n.tr("\(n) came back to see you!", "\(n)回来看你啦", "\(n)回來看你囉"),
            body: L10n.tr("\(n) lives with a new family now and dropped by to say hi. It will stay for a little while. Right-click it if you'd like to bring it back home.",
                          "\(n)现在住在新家，特地回来看看你，会待一会儿再走。想把它接回家的话，右键它就行。",
                          "\(n)現在住在新家，特地回來看看你，會待一會兒再走。想把牠接回家的話，右鍵牠就行。"),
            target: .visitor,
            button: L10n.tr("OK", "好的", "好的"))
    }

    /// 做客的它还要待多久
    var visitLine: String {
        guard let v = giveaway.visit else { return "" }
        if v.leavingSince != nil { return L10n.tr("Heading back to its new home", "要回新家啦", "要回新家囉") }
        let left = Format.duration(max(0, v.leaveAt - clock.total))
        return L10n.tr("Visiting from its new home · leaves in \(left)", "从新家回来做客 · 再待 \(left)", "從新家回來做客 · 再待 \(left)")
    }

    /// 信息面板：做客的猫、正在走的猫、能不能送人
    func decorateGiveaway(_ info: inout MenuInfo, for cat: CatController) {
        if isVisitingPet(cat), let r = giveaway.visit?.catRecord {
            info.isVisitor = true
            info.title = "\(r.name) · " + L10n.tr("Visiting", "回来做客", "回來做客")
            info.growthLine = visitLine
            info.canAdopt = true                            // 猫随时都能接回家
            info.canRename = false
            info.canGiveAway = false
            info.giveAwayTitle = L10n.tr("💌 Lives with a new family now", "💌 现在住在新家，回来做客", "💌 現在住在新家，回來做客")
            return
        }
        if giveaway.departing.contains(where: { $0.cat === cat }) {
            info.growthLine = L10n.tr("On the way to its new home", "正在去新家的路上", "正在去新家的路上")
            info.canAdopt = false
            info.canRename = false
            info.canGiveAway = false
            info.giveAwayTitle = L10n.tr("💌 Off to a new home", "💌 去新家啦", "💌 去新家囉")
            return
        }
        let block = GiveAwayRules.catBlock(isStray: cat.isStray, isVisitor: false, residentCats: records.count,
                                           otherPets: residentPetCount - records.count)
        info.canGiveAway = block == nil
        switch block {
        case .none:
            info.giveAwayTitle = L10n.tr("💝 Give to a New Home", "💝 送给新家", "💝 送給新家")
        case .some(.onlyPet):
            info.giveAwayTitle = L10n.tr("💝 Your only pet stays with you", "💝 只有它一只，留在家里陪你", "💝 只有牠一隻，留在家裡陪你")
        case .some(.visitor), .some(.outOnWalk):
            info.giveAwayTitle = L10n.tr("🐾 Just dropping by", "🐾 它是来串门的", "🐾 牠是來串門的")
        }
    }
}
