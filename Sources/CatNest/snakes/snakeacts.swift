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

/// 挑下一件事时要知道的周围情况（拆成一个结构体，测试时可以直接填）
struct SnakeChoiceContext {
    var boxFree = false             // 地上有空着的纸箱
    var toyNearby = false           // 地上有能盘上去的玩具
    var buddyAsleep = false         // 附近有睡着的猫或狗
    var canShed = false             // 好久没蜕皮了
    var hungry = false
    var daytime = true
    var calm = false                // 安静模式
}

/// 蛇的"脑子"：挑下一件事、去纸箱和玩具那里、挨着伙伴睡觉、和猫狗打交道、被你照顾
extension Snake {

    // MARK: - 挑下一件事

    /// 每件事的权重（纯函数，方便测试）。数越大越容易被挑中
    static func choiceWeights(_ c: SnakeChoiceContext) -> [(Double, Act)] {
        if c.calm {
            return [(30, .coil), (30, .sleep), (20, .rest), (12, .bask), (c.buddyAsleep ? 20 : 0, .cuddle)]
        }
        let lazy: Double = c.hungry ? 1.5 : 1
        let active: Double = c.hungry ? 0.6 : 1
        let night: Double = c.daytime ? 1 : 2
        var list: [(Double, Act)] = []
        list.append((26 * active, .slither))
        list.append((10 * lazy, .rest))
        list.append((10, .tongue))
        list.append((8 * active, .raise))
        list.append((8 * lazy, .coil))
        list.append((6 * lazy * night, .sleep))
        list.append((c.daytime ? 7 : 2, .bask))
        list.append((4, .yawn))
        list.append((c.boxFree ? 7 : 0, .inBox))
        list.append((c.toyNearby ? 5 : 0, .coilToy))
        list.append((c.buddyAsleep ? 10 : 0, .cuddle))
        list.append((c.canShed ? 3 : 0, .shed))
        return list
    }

    /// 每个动作平时做多久（秒）
    static func defaultDuration(_ a: Act) -> Double {
        switch a {
        case .rest: return .random(in: 4...8)
        case .tongue: return 1.6
        case .raise: return .random(in: 3...5)
        case .alert: return 2.4
        case .turn: return 0.5
        case .coil: return .random(in: 6...12)
        case .sleep: return .random(in: 25...60)
        case .bask: return .random(in: 10...20)
        case .yawn: return 1.8
        case .happy: return 1.8
        case .eat: return 2.4
        case .follow: return .random(in: 5...8)
        case .inBox: return .random(in: 20...45)
        case .coilToy: return .random(in: 15...30)
        case .cuddle: return .random(in: 30...70)
        case .shed: return 3.2
        case .slither, .dragged, .falling: return 60
        }
    }

    func decide(_ now: CFTimeInterval) {
        if room.neatMode {
            neatDecide(now)
            return
        }
        let calm = room.loop?.calmMode == true
        // 鼠标就在旁边：抬头看看，或者跟着它爬几步
        let m = NSEvent.mouseLocation
        let mouseNear = abs(m.x - headX) < 180 && m.y > pos.y - 20 && m.y < pos.y + 200
        if !calm && mouseNear && Double.random(in: 0..<1) < 0.35 {
            if abs(m.x - headX) > 60 {
                startFollow(now)
            } else {
                set(.raise, now, .random(in: 2.5...4))
            }
            return
        }
        let options = Self.choiceWeights(choiceContext(calm: calm)).map { pair -> (Double, Act) in
            (recentActs.contains(pair.1) ? pair.0 * 0.3 : pair.0, pair.1)
        }
        let chosen = pickWeighted(options)
        remember(chosen)
        begin(chosen, now)
    }

    func choiceContext(calm: Bool) -> SnakeChoiceContext {
        var c = SnakeChoiceContext()
        c.calm = calm
        c.boxFree = freeBox() != nil
        c.toyNearby = coilableToy() != nil
        c.buddyAsleep = sleepingBuddy() != nil
        c.canShed = CACurrentMediaTime() >= nextShedAt
        c.hungry = isHungry
        let hour = Calendar.current.component(.hour, from: Date())
        c.daytime = hour >= 8 && hour < 20
        return c
    }

    func remember(_ a: Act) {
        recentActs.append(a)
        if recentActs.count > 4 { recentActs.removeFirst() }
    }

    func pickWeighted(_ options: [(Double, Act)]) -> Act {
        let total = options.reduce(0.0) { $0 + max(0, $1.0) }
        var r = Double.random(in: 0..<max(total, 0.0001))
        for (w, a) in options {
            r -= max(0, w)
            if r < 0 { return a }
        }
        return options.last?.1 ?? .rest
    }

    /// 开始做一件事
    func begin(_ a: Act, _ now: CFTimeInterval) {
        let (lo, hi) = walkRange(lastFloor)
        switch a {
        case .slither:
            var x = CGFloat.random(in: lo...hi)
            if abs(x - pos.x) < 60 { x = min(max(pos.x + (Bool.random() ? 150 : -150), lo), hi) }
            walk(to: x, then: Bool.random() ? .tongue : .rest, now)
        case .inBox:
            if let box = freeBox() {
                errandToy = box
                walk(to: box.pos.x, then: .inBox, now)
            } else {
                set(.coil, now, Self.defaultDuration(.coil))
            }
        case .coilToy:
            if let toy = coilableToy() {
                errandToy = toy
                walk(to: toy.pos.x, then: .coilToy, now)
            } else {
                set(.rest, now, Self.defaultDuration(.rest))
            }
        case .cuddle:
            if !goToBuddy(now) { set(.sleep, now, Self.defaultDuration(.sleep)) }
        case .shed:
            nextShedAt = now + .random(in: 1500...2400)
            set(.shed, now, Self.defaultDuration(.shed))
            spawnSparkles(2)
        case .follow:
            startFollow(now)
        case .sleep:
            // 有饲养箱、里面没有别的蛇在睡：爬回去睡
            if let bed = terrariumBed() {
                walk(to: bed, then: .sleep, now)
            } else {
                set(.sleep, now, Self.defaultDuration(.sleep))
            }
        default:
            set(a, now, Self.defaultDuration(a))
        }
    }

    /// 整理时：醒着待在自己的位置（见 NeatBeds.swift），偶尔爬一小段，困了才睡
    func neatDecide(_ now: CFTimeInterval) {
        guard let bed = room.neatBed(of: id) else { neatIdle(now); return }
        let (lo, hi) = walkRange(lastFloor)
        let x = room.neatX(bed, home: .terrarium).map { min(max($0, lo), hi) }
        switch NeatRules.next(atPlace: x.map { abs($0 - pos.x) < 4 } ?? false, sleepy: false, roll: .random(in: 0..<1)) {
        case .stroll:
            walk(to: min(max(pos.x + (Bool.random() ? 1 : -1) * .random(in: 70...160), lo), hi), then: .tongue, now)
        case .goHome:
            if let x {
                walk(to: x, then: .rest, now)
            } else if !room.playhouse.moveIn(self, bed, room: room, now) {
                set(.rest, now, 1.5)
            }
        default:
            neatIdle(now)
        }
    }

    /// 在自己的位置上：趴着、盘着、吐信子、抬头看看，偶尔打个盹
    func neatIdle(_ now: CFTimeInterval) {
        let a: Act = NeatRules.dozy() ? .sleep : pickWeighted([(18, .rest), (18, .coil), (14, .tongue), (10, .raise)])
        set(a, now, a == .sleep ? .random(in: 40...90) : Self.defaultDuration(a))
    }

    /// 开始 / 结束整理时：马上重新想想要干嘛
    func settle(_ now: CFTimeInterval) {
        guard !touring, act != .dragged, act != .falling, act != .shed else { return }
        interrupt()
        set(.rest, now, .random(in: 0.2...1.2))
    }

    /// 饲养箱里睡觉的地方（没有饲养箱、或者别的蛇已经睡在里面 / 正爬过去，就是 nil）
    func terrariumBed() -> CGFloat? {
        guard let h = room.home(.terrarium), h.placed else { return nil }
        let bed = h.bedX
        let others: [Double] = room.snakes.compactMap { s in
            guard s !== self else { return nil }
            if s.act == .sleep { return Double(s.pos.x) }
            if s.afterArrive == .sleep, let t = s.targetX { return Double(t) }
            return nil
        }
        guard !PetHomeRules.bedTaken(bedX: Double(bed), sleepersX: others, tolerance: Double(h.halfWidth)) else { return nil }
        return bed
    }

    func startFollow(_ now: CFTimeInterval) {
        followUntil = now + .random(in: 5...8)
        followMoving = false
        set(.follow, now, followUntil - now)
    }

    /// 爬到目的地了
    func arrive(_ now: CFTimeInterval) {
        let next = afterArrive
        afterArrive = .rest
        switch next {
        case .inBox:
            if let box = errandToy, boxUsable(box), abs(box.pos.x - pos.x) < 30 {
                enterBox(box, now)
            } else {
                errandToy = nil
                set(.tongue, now, 1.4)
            }
        case .coilToy:
            if let toy = errandToy, toyUsable(toy), abs(toy.pos.x - pos.x) < 30 {
                pos.x = toy.pos.x
                set(.coilToy, now, Self.defaultDuration(.coilToy))
                spawnHearts(1)
            } else {
                errandToy = nil
                set(.tongue, now, 1.4)
            }
        case .cuddle:
            goingToBuddy = false
            if let x = buddyX, buddyStillAsleep {
                facingLeft = x < pos.x
                set(.cuddle, now, Self.defaultDuration(.cuddle))
                spawnHearts(1)
            } else {
                buddyCat = nil
                buddyDog = nil
                set(.coil, now, 4)
            }
        default:
            set(next, now, Self.defaultDuration(next))
        }
    }

    /// 路上看看要去的东西还在不在（纸箱被拿走了、伙伴醒了……就算了）
    func refreshErrand(_ now: CFTimeInterval) {
        if let toy = errandToy {
            let ok = afterArrive == .inBox ? boxUsable(toy) : toyUsable(toy)
            if ok {
                targetX = toy.pos.x
            } else {
                interrupt()
                set(.tongue, now, 1.4)
            }
        } else if goingToBuddy && !buddyStillAsleep {
            interrupt()
            set(.rest, now, 3)
        }
    }

    // MARK: - 纸箱

    /// 地上空着的纸箱（没有猫在玩、没有别的蛇要去）
    func freeBox() -> Toy? {
        let (lo, hi) = walkRange(lastFloor)
        return room.floorToys.first { toy in
            toy.kind == .box && boxUsable(toy) && toy.pos.x > lo - 60 && toy.pos.x < hi + 60
                && !room.snakes.contains { $0 !== self && $0.errandToy === toy }
        }
    }

    func boxUsable(_ box: Toy) -> Bool {
        box.isOnFloor && box.onGround && !box.occupied && box.claimedBy == nil && abs(box.vel.dx) < 1
    }

    /// 钻进纸箱：纸箱自己的窗口藏起来，由蛇的窗口画（和猫钻纸箱一样）
    func enterBox(_ box: Toy, _ now: CFTimeInterval) {
        errandToy = box                     // 记住住在哪个纸箱里（出来时要把它还回去）
        box.occupied = true
        box.vel = .zero
        pos.x = box.pos.x
        set(.inBox, now, Self.defaultDuration(.inBox))
        Log.debug("\(name) 钻进了纸箱")
    }

    func stepBox(_ now: CFTimeInterval) {
        guard let box = errandToy else {
            set(.rest, now, 2)
            return
        }
        if box.claimedBy != nil || box.heldByUser || box.inCabinet || now >= actUntil {
            popOutOfBox(now)
            return
        }
        pos.x = box.pos.x
    }

    /// 从纸箱里爬出来，往前爬一小段
    func popOutOfBox(_ now: CFTimeInterval) {
        leaveBoxQuietly()
        spawnSparkles(1)
        let (lo, hi) = walkRange(lastFloor)
        let dir: CGFloat = facingLeft ? -1 : 1
        walk(to: min(max(pos.x + dir * 90, lo), hi), then: .tongue, now)
    }

    /// 离开纸箱（不做动作）：纸箱重新显示出来
    func leaveBoxQuietly() {
        if act == .inBox, let box = errandToy { box.occupied = false }
        errandToy = nil
    }

    // MARK: - 盘在玩具上

    static let coilKinds: [ToyKind] = [.yarn, .bell, .mouse, .fish, .catnip, .scratcher]

    func coilableToy() -> Toy? {
        let (lo, hi) = walkRange(lastFloor)
        let list = room.floorToys.filter { toy in
            Self.coilKinds.contains(toy.kind) && toyUsable(toy) && toy.pos.x > lo && toy.pos.x < hi
                && !room.snakes.contains { $0 !== self && $0.errandToy === toy }
        }
        return list.randomElement()
    }

    func toyUsable(_ toy: Toy) -> Bool {
        toy.isOnFloor && toy.onGround && toy.claimedBy == nil && abs(toy.vel.dx) < 1
    }

    func stepCoilToy(_ now: CFTimeInterval) {
        guard let toy = errandToy, toy.isOnFloor, toy.claimedBy == nil, abs(toy.pos.x - pos.x) < 10 else {
            errandToy = nil
            set(.tongue, now, 1.4)              // 玩具被拿走了 / 猫来玩了：让开
            return
        }
        if now >= actUntil {
            errandToy = nil
            finish(now)
        }
    }

    // MARK: - 挨着睡着的猫狗一起睡

    /// 附近睡着的猫或狗（在地上的）
    func sleepingBuddy() -> (x: CGFloat, cat: CatController?, dog: Dog?)? {
        for cat in room.cats where cat.isShowing && cat.activity == .sleeping && cat.surface == .ground
            && !cat.inCondo && cat.inBox == nil && abs(cat.pos.x - pos.x) < 700 {
            return (cat.pos.x, cat, nil)
        }
        for dog in room.dogs where !dog.isOut && !room.isTucked(dog.id) && Self.dogSleeping(dog.act) && abs(dog.pos.x - pos.x) < 700 {
            return (dog.pos.x, nil, dog)
        }
        return nil
    }

    static func dogSleeping(_ a: Dog.Act) -> Bool { a == .sleep || a == .cuddle || a == .lie }

    var buddyX: CGFloat? { buddyCat?.pos.x ?? buddyDog?.pos.x }

    var buddyStillAsleep: Bool {
        if let c = buddyCat { return c.activity == .sleeping && c.surface == .ground }
        if let d = buddyDog { return !d.isOut && Self.dogSleeping(d.act) }
        return false
    }

    /// 爬到睡着的伙伴旁边
    func goToBuddy(_ now: CFTimeInterval) -> Bool {
        guard let b = sleepingBuddy() else { return false }
        let (lo, hi) = walkRange(lastFloor)
        let gap = 24 * ps
        var x = b.x + (pos.x < b.x ? -gap : gap)
        if x < lo || x > hi { x = b.x + (pos.x < b.x ? gap : -gap) }       // 这边挤不下，换另一边
        guard x >= lo - 1, x <= hi + 1 else { return false }
        buddyCat = b.cat
        buddyDog = b.dog
        goingToBuddy = true
        walk(to: x, then: .cuddle, now)
        return true
    }

    func stepCuddle(_ now: CFTimeInterval) {
        emitZzz(now)
        if now >= actUntil || !buddyStillAsleep {
            buddyCat = nil
            buddyDog = nil
            wakeUp(now)
        }
    }

    // MARK: - 蜕皮

    /// 蜕完皮：在尾巴那里留下一张淡淡的皮（猫会去拍它），自己往前爬开
    func finishShed(_ now: CFTimeInterval) {
        sheds += 1
        mood = min(1, mood + 0.1)
        let dir: CGFloat = facingLeft ? -1 : 1
        let skin = SnakeSkin(x: pos.x - dir * 6 * ps, floorY: lastFloor.y, image: book.skin(), now: now)
        if skins.count >= 2 { skins.removeFirst().remove() }
        skins.append(skin)
        spawnSparkles(3)
        onShed?(self)
        Log.debug("\(name) 蜕了一次皮")
        let (lo, hi) = walkRange(lastFloor)
        walk(to: min(max(pos.x + dir * 110, lo), hi), then: .tongue, now)
    }

    // MARK: - 你照顾它

    /// 点一下：眯眼笑、冒爱心
    func pet() {
        let now = CACurrentMediaTime()
        if act == .inBox { leaveBoxQuietly() }
        interrupt()
        spawnHearts(3)
        mood = min(1, mood + 0.08)
        if now - lastPetAt > 4 { bond = min(100, bond + 1) }
        lastPetAt = now
        set(.happy, now, 1.8)
        queue = [(.tongue, 1.4)]
        room.requestFrame()
    }

    /// 滚轮挠下巴：舒服得一直眯着眼
    func chinRub() {
        let now = CACurrentMediaTime()
        guard act != .dragged && act != .falling else { return }
        if act != .happy {
            interrupt()
            set(.happy, now, 2.2)
        } else {
            actUntil = max(actUntil, now + 1.2)
        }
        spawnHearts(1)
        mood = min(1, mood + 0.03)
        if now - lastRubAt > 6 { bond = min(100, bond + 0.5) }
        lastRubAt = now
        room.requestFrame()
    }

    /// 喂一块零食。太饱了就不吃（吐吐舌头），返回 false
    @discardableResult
    func feedTreat() -> Bool {
        let now = CACurrentMediaTime()
        guard act != .dragged && act != .falling else { return false }
        interrupt()
        guard let full = SnakeRules.afterTreat(fullness) else {
            set(.tongue, now, 1.6)
            room.requestFrame()
            return false
        }
        fullness = full
        mood = min(1, mood + 0.15)
        bond = min(100, bond + 1.5)
        treatsFed += 1
        spawnHearts(3)
        set(.eat, now, 2.4)
        queue = [(.happy, 1.6)]
        room.requestFrame()
        return true
    }

    // MARK: - 和猫狗打交道

    /// 现在能不能被打扰（被拎着、在吃东西、在睡觉时就算了）
    var canBeBothered: Bool {
        switch act {
        case .dragged, .falling, .inBox, .eat, .sleep, .cuddle, .shed: return false
        default: return placed
        }
    }

    /// 猫会远远地来看蛇（猫那边的"好奇点"，见 Attraction.swift）；蜕下的皮猫会去拍
    var attractions: [Attraction] {
        if room.isTucked(id) { return [] }
        var list: [Attraction] = skins.map(\.attraction)
        if placed && !room.hidden && act != .dragged && act != .falling && act != .inBox {
            let me = Attraction(id: "snake-\(id.uuidString)", x: headX, kind: .wary, weight: 5,
                                onVisit: { [weak self] cat in self?.catCame(cat) })
            list.append(me)
        }
        return list
    }

    /// 猫走到旁边坐下了：蛇抬起头，两个互相盯着看一会儿，然后猫往后一跳走开
    func catCame(_ cat: CatController) {
        let now = CACurrentMediaTime()
        guard canBeBothered else { return }
        interrupt()
        standoffCat = cat
        catStage = 0
        catNextAt = now + 3
        let catOnLeft = cat.pos.x < pos.x
        if catOnLeft != facingLeft {
            turnThen = .alert
            set(.turn, now, 0.5)
        } else {
            set(.alert, now, 3.2)
        }
        spawnSparkles(1)
        Log.debug("\(cat.name) 来看 \(name)，互相盯着")
    }

    /// 每帧看看：猫的对峙到哪一步了、要不要叫一只狗过来闻闻
    func watchFriends(_ now: CFTimeInterval) {
        if let cat = standoffCat, now >= catNextAt { stepCatStandoff(cat, now) }
        if now >= nextDogCheckAt {
            nextDogCheckAt = now + .random(in: 30...70)
            inviteDog(now)
        }
        if let dog = visitingDog { stepDogVisit(dog, now) }
    }

    private func stepCatStandoff(_ cat: CatController, _ now: CFTimeInterval) {
        if catStage == 0 {
            // 盯够了：猫吓一小跳
            if cat.activity == .sitting && cat.surface == .ground && abs(cat.pos.x - headX) < 300 {
                cat.startAct(.hop, now)
                catStage = 1
                catNextAt = now + 0.5
            } else {
                standoffCat = nil
            }
            return
        }
        // 然后往后退开几步
        let away: CGFloat = cat.pos.x < headX ? -1 : 1
        if cat.activity == .acting(.hop) || cat.activity == .sitting {
            cat.walk(to: cat.pos.x + away * 90, now)
        }
        standoffCat = nil
        if act == .alert { set(.tongue, now, 1.4) }
    }

    /// 叫一只闲着的狗过来，站在蛇的脸前面闻一闻 / 歪着头看
    private func inviteDog(_ now: CFTimeInterval) {
        guard visitingDog == nil, canBeBothered, act != .slither, act != .follow,
              Double.random(in: 0..<1) < 0.5 else { return }
        let near = room.dogs.filter { $0.isAvailableForSocial && abs($0.pos.x - pos.x) < 520 }
        guard let dog = near.randomElement() else { return }
        let side: CGFloat = facingLeft ? -1 : 1
        dog.walkToSocial(x: headX + side * 52, then: Bool.random() ? .sniff : .headTilt,
                         faceLeft: side > 0, duration: 3, now: now)
        visitingDog = dog
        dogStage = 0
        dogNextAt = now + 14
        Log.debug("\(dog.name) 过来看看 \(name)")
    }

    private func stepDogVisit(_ dog: Dog, _ now: CFTimeInterval) {
        if dog.isOut || dog.act == .dragged || dog.act == .falling || (dogStage == 0 && now > dogNextAt) {
            visitingDog = nil
            return
        }
        if dogStage == 0 {
            guard dog.act == .sniff || dog.act == .headTilt, abs(dog.pos.x - headX) < 110 else { return }
            dogStage = 1
            dogNextAt = now + 1.6
            if canBeBothered {
                interrupt()
                set(.alert, now, 2.6)
            }
            return
        }
        guard now >= dogNextAt else { return }
        visitingDog = nil
        if Double.random(in: 0..<1) < 0.55 {
            // 汪！蛇吓得缩成一团，过一会儿吐吐舌头
            dog.performSocial(.bark, faceLeft: dog.facingLeft, duration: 1.2, now: now)
            dog.emitNote()
            if canBeBothered {
                set(.coil, now, 3)
                queue = [(.tongue, 1.4)]
            }
        } else {
            // 狗摇着尾巴坐下，两个算是交了朋友
            dog.performSocial(.wagSit, faceLeft: dog.facingLeft, duration: 2.5, now: now, hearts: 1)
            if canBeBothered {
                set(.tongue, now, 1.6)
                spawnHearts(1)
            }
        }
    }
}
