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

/// 一次流浪猫串门
struct StrayVisit {
    var record: CatRecord           // 它的临时档案（不进 records，不占家里的名额）
    let cat: CatController
    var leaveAt: Double             // 陪伴时钟走到这里就要走了
    var ate = false                 // 在你家吃过东西（以后多半还会来）
    var leavingSince: Double?       // 开始往外走的时刻（陪伴时钟）
}

/// 流浪猫来串门：每隔几个陪伴小时，从天上跳下来一只不认识的猫。
/// 它和你家的猫一起玩、蹭蹭、互相舔毛，待十几二十分钟就走。
/// - 喂过它（碗里的饭、猫条、手喂都算），它记住你家，下次多半还是它来，而且来得更勤
/// - 右键它点"收养它"，它就成了你家的猫（家里要有空位）
/// - 它和你家的异性成年猫看对眼，会生下一只小猫留给你：家里就有了新的花色
extension AppDelegate {

    /// 两次串门之间隔多久（陪伴秒数）。吃过你家饭的那只来得更勤；在主人活跃时段内也会稍微缩短间隔
    private func strayGap() -> Double {
        // 写成 Double 常量，免得编译器猜类型猜太久（GitHub 上的编译器会因此报错）
        let hour: Double = 3600
        let range: ClosedRange<Double> = save.strayFriend != nil ? (2 * hour)...(4 * hour) : (3 * hour)...(6 * hour)
        let base = Double.random(in: range)
        if let peak = save.ownerHabits?.peakHour {
            let nowHour = Calendar.current.component(.hour, from: Date())
            let diff = min(abs(nowHour - peak), 24 - abs(nowHour - peak))
            if diff <= 2 { return base * 0.8 }
        }
        return base
    }

    /// 每 1.5 秒看一次（slowTick 里调用）
    func strayTick() {
        let now = clock.total
        if stray != nil {
            tickVisit(now)
            return
        }
        guard loop.isRunning, !save.userHidden, workflowContext == .normal, !focusSession.isActive else { return }
        guard giveaway.visit == nil, !awaitingStarter else { return }    // 还没选第一只动物：先不来    // 送走的宠物正回来做客：这次先不来
        if options.debugStray {
            guard Date().timeIntervalSince(launchedAt) > 3 else { return }
        } else {
            guard let next = save.strayNextAt else {
                save.strayNextAt = now + Double.random(in: 3600.0...7200.0)   // 第一次：一两个小时后
                return
            }
            guard now >= next else { return }
        }
        startVisit()
    }

    /// 来了一只流浪猫
    private func startVisit() {
        var r: CatRecord
        if let friend = save.strayFriend, Double.random(in: 0..<1) < 0.7 {
            r = friend                                  // 老朋友又来了
        } else {
            r = CatRecord(name: freshName(), coat: .random(), sex: Bool.random() ? .female : .male)
            r.bornAt = clock.total - 60 * 3600          // 已经是大猫了
            fillPersonality(&r)
        }
        let cat = makeCat(r)
        cat.isStray = true
        cat.needs.fullness = min(cat.needs.fullness, 0.35)     // 一路走来有点饿，会去碗里找吃的
        let oldAte = cat.onAte
        cat.onAte = { [unowned self] in
            oldAte?()
            self.strayAte()
        }
        let oldEvent = cat.onEvent
        cat.onEvent = { [unowned self] event in
            oldEvent?(event)
            switch event {
            case .ateTreat, .handFed: self.strayAte()
            default: break
            }
        }
        let stay: Double = options.debugStray ? 90 : Double.random(in: 900.0...1800.0)   // 15 到 30 分钟
        stray = StrayVisit(record: r, cat: cat, leaveAt: clock.total + stay)
        save.strayNextAt = clock.total + stay + strayGap()     // 先排好下一次（中途退出 App 也不会马上又来）
        loop.add(cat)
        let again = save.strayFriend?.id == r.id
        writeDiary(again
                   ? L10n.tr("\(r.name) the stray came back to visit", "流浪猫\(r.name)又来串门了", "流浪貓\(r.name)又來串門了")
                   : L10n.tr("A stray named \(r.name) came to visit", "一只叫\(r.name)的流浪猫来串门了", "一隻叫\(r.name)的流浪貓來串門了"))
        Log.debug("流浪猫来了：\(r.name)\(r.sex.symbol)（\(r.coat.summary)），待 \(Int(stay)) 秒")
        after(2.5) { [weak self] in self?.announceStray() }
        if options.debugBreed { after(10) { [weak self] in self?.debugStrayBirth() } }
    }

    /// --debug-stray --debug-breed：10 秒后直接让流浪猫和你家一只异性的猫生一只小猫（测试用）
    private func debugStrayBirth() {
        guard let s = stray, let mate = cats.first(where: { !$0.isStray && $0.sex != s.cat.sex }) else { return }
        let (mother, father) = s.cat.sex == .female ? (s.cat, mate) : (mate, s.cat)
        loop.onBirth?(mother, father)
    }

    /// 气泡告诉你来了客人、能做什么
    private func announceStray() {
        guard let s = stray, !save.userHidden else { return }
        let n = s.record.name
        tutorial.showNote(
            title: L10n.tr("A visitor!", "有客人来啦", "有客人來囉"),
            body: L10n.tr("\(n) is a stray dropping by for a while. Feed it and it will come back more often. Right-click it to take it in.",
                          "\(n)是一只来串门的流浪猫，会待一会儿再走。喂它吃点东西，它以后会常来；右键它可以收养。",
                          "\(n)是一隻來串門的流浪貓，會待一會兒再走。餵牠吃點東西，牠以後會常來；右鍵牠可以收養。"),
            target: .stray,
            button: L10n.tr("OK", "好的", "好的"))
    }

    /// 流浪猫在你家吃了东西
    private func strayAte() {
        guard let s = stray, !s.ate else { return }
        stray?.ate = true
        writeDiary(L10n.tr("\(s.record.name) the stray ate at your place", "流浪猫\(s.record.name)在你家吃了顿饭", "流浪貓\(s.record.name)在你家吃了頓飯"))
        persist()
    }

    /// 到点了就往外走，走到头就消失
    private func tickVisit(_ now: Double) {
        guard let s = stray else { return }
        let cat = s.cat
        guard let since = s.leavingSince else {
            guard now >= s.leaveAt, cat.activity != .dragged else { return }
            stray?.leavingSince = now
            startWalkingOff(cat)
            return
        }
        if walkOffStep(cat, since: since, now: now) { finishVisit() }
    }

    /// 让一只猫开始往外走（流浪猫回家、送走的猫去新家都用它）
    func startWalkingOff(_ cat: CatController) {
        cat.isLeaving = true
        if case .ground = cat.surface, cat.activity != .dragged { cat.headForExit(CACurrentMediaTime()) }
    }

    /// 往外走的猫每 1.5 秒看一次：走到头了（或者一分钟还没走到）返回 true，该让它消失了
    func walkOffStep(_ cat: CatController, since: Double, now: Double) -> Bool {
        let onGround: Bool
        if case .ground = cat.surface { onGround = cat.activity != .airborne && cat.activity != .dragged } else { onGround = false }
        if onGround && abs(cat.pos.x - cat.exitX) < 6 { return true }
        if now - since > 60 { return true }             // 一分钟还没走到（被拖着玩、在爬架上……）就直接走
        if onGround, !cat.isWalkingToExit { cat.headForExit(CACurrentMediaTime()) }
        return false
    }

    /// 流浪猫走了
    func finishVisit() {
        guard let s = stray else { return }
        rememberStray()
        stray = nil
        s.cat.dropPlans()
        s.cat.cleanupPlay()
        loop.remove(s.cat)
        s.cat.dismiss()
        if panelCatID == s.cat.id {
            infoPanel.close()
            panelCatID = nil
        }
        save.strayNextAt = clock.total + strayGap()
        writeDiary(s.ate
                   ? L10n.tr("\(s.record.name) went home full and happy", "\(s.record.name)吃饱了，回去了，下次还会来", "\(s.record.name)吃飽了，回去了，下次還會來")
                   : L10n.tr("\(s.record.name) the stray wandered off", "流浪猫\(s.record.name)回去了", "流浪貓\(s.record.name)回去了"))
        Log.debug("流浪猫走了：\(s.record.name)")
        statusBar.refresh()
        persist()
    }

    /// 收养正在串门的流浪猫
    func adoptStray() {
        guard let s = stray, hasRoom(forCat: true) else { return }
        var r = s.record
        r.needs = s.cat.needs
        stray = nil
        s.cat.isStray = false
        s.cat.isLeaving = false
        if save.strayFriend?.id == r.id { save.strayFriend = nil }
        records.append(r)
        save.strayNextAt = clock.total + strayGap()
        s.cat.celebrate()
        addFish(5)
        writeDiary(L10n.tr("You took in \(r.name). It lives here now", "你收养了\(r.name)，它现在是你家的猫了", "你收養了\(r.name)，牠現在是你家的貓了"))
        Log.debug("收养了流浪猫：\(r.name)")
        infoPanel.refreshIfVisible()
        statusBar.refresh()
        persist()
    }

    /// 流浪猫当了爸爸或妈妈：小猫留下，它再待一分钟就走。它认得你家了，以后还会来
    func strayHadKitten() {
        guard let s = stray else { return }
        stray?.ate = true
        stray?.leaveAt = min(s.leaveAt, clock.total + 60)
        writeDiary(L10n.tr("\(s.record.name) left the kitten with you", "\(s.record.name)把小猫留在了你家", "\(s.record.name)把小貓留在了你家"))
    }

    /// 存档时调用：吃过你家饭的流浪猫记下来，下次多半还是它
    func rememberStray() {
        guard let s = stray, s.ate else { return }
        var r = s.record
        r.needs = s.cat.needs
        r.needs.fullness = 0.8
        save.strayFriend = r
    }

    /// 信息面板上流浪猫那一行
    var strayLine: String {
        guard let s = stray else { return "" }
        if s.leavingSince != nil { return L10n.tr("Heading home", "要回去啦", "要回去囉") }
        let left = Format.duration(max(0, s.leaveAt - clock.total))
        return L10n.tr("Just visiting · leaves in \(left)", "来串门的 · 再待 \(left)", "來串門的 · 再待 \(left)")
    }
}

extension CatController {
    /// 流浪猫要走：往脚下这条路近的那一头走
    var exitX: CGFloat {
        let range = currentTerrain.walkRange(halfWidth: halfWidth)
        return (pos.x - range.lowerBound) < (range.upperBound - pos.x) ? range.lowerBound : range.upperBound
    }

    var isWalkingToExit: Bool {
        if case .walking(let tx) = activity { return abs(tx - exitX) < 6 }
        return false
    }

    func headForExit(_ now: CFTimeInterval) {
        dropPlans()
        cleanupPlay()
        walk(to: exitX, now)
    }
}
