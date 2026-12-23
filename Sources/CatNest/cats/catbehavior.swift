#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 猫此刻在做什么（状态机的"状态"）
enum Activity: Equatable {
    case walking(targetX: CGFloat)
    case sitting
    case licking        // 舔毛
    case loafing        // 趴着
    case sleeping
    case eating
    case crouching      // 起跳前蹲一下
    case airborne       // 在空中（跳跃或下落），受重力影响
    case dragged        // 被鼠标拎着
    case playing        // 在玩玩具（具体步骤见 CatPlay.swift）
    case rolling        // 翻肚皮让你揉（滚轮）
    case treating       // 在舔猫条
    case acting(Act)    // 在做一个小动作（伸懒腰、打哈欠……见 CatActs.swift）
}

/// 猫脚下踩着什么
enum Surface: Equatable {
    case ground                                     // Dock 上方
    case window(id: CGWindowID, offsetX: CGFloat)   // 某个窗口的顶边；offsetX = 离窗口左边多远
    case cabinet(offsetX: CGFloat)                  // 小橱柜顶上
    case tree(spot: Int, offsetX: CGFloat)          // 猫爬架上的某个地方（见 CatTree.swift）
}

/// 一次跳跃的计划
struct JumpPlan {
    var target: CGPoint
    var windowID: CGWindowID?
    var apexExtra: CGFloat      // 比起点和终点中较高的那个，再往上跳多高
}

/// 随机选择时的候选项
private enum Choice {
    case walk, sit, lick, loaf, sleep
    case jumpUp(JumpPlan)     // 跳上窗口
    case jumpDown             // 从窗口 / 柜子上跳下来
    case play(Toy)            // 去玩一个玩具
    case climbCabinet         // 爬到柜子上
    case beg, sulk, zoomies   // 讨食、闷闷不乐、疯跑（看状态）
    case visitCursor          // 去鼠标旁边坐着（亲密度 2 级）
    case gift(Toy)            // 叼玩具送给你（亲密度 4 级）
    case visitCat(CatController)   // 去找另一只猫蹭蹭
    case use(Station)              // 去碗边吃饭 / 去饮水机喝水
    case begWater                  // 渴了但没水
    case act(Act)                  // 做一个小动作
    case tree(TreeChoice)          // 跟猫爬架有关的事（见 CatTreeBehavior.swift）
    case attraction(Attraction)    // 去看看鱼缸、蛇之类（见 Attraction.swift）
}

/// 行为决策：做完一件事之后，按权重随机挑下一件。
extension CatController {

    func setActivity(_ a: Activity, _ now: CFTimeInterval, duration: Double = 0) {
        if a != activity { Log.debug("\(activity) → \(a)") }
        activity = a
        if a != .eating {                             // 被打断了就不算吃完
            usingStation?.user = nil
            usingStation = nil
            if let k = kibble {                       // 手喂的猫粮没吃完：留在原地
                kibble = nil
                k.abandon()
            }
        }
        activityStart = now
        activityEnd = now + (debugFast ? duration * 0.2 : duration)
    }

    /// 从屏幕上方掉下来登场
    func spawn(_ now: CFTimeInterval) {
        guard let screen = NSScreen.screens.first else { return }
        let vf = screen.visibleFrame
        let x = CGFloat.random(in: (vf.minX + 120)...max(vf.minX + 121, vf.maxX - 120))
        pos = CGPoint(x: x, y: vf.maxY - catHeight - 10)
        surface = .ground
        startFalling(ignoring: nil, now)
    }

    // MARK: - 挑下一件事

    private func diurnalFactors() -> (sleepBias: Double, activeBias: Double) {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour >= 22 || hour < 6 { return (1.45, 0.75) }
        if hour >= 6 && hour < 11 { return (0.85, 1.25) }
        return (1.0, 1.0)
    }

    private func choiceKey(for choice: Choice) -> String {
        switch choice {
        case .walk: return "walk"
        case .sit: return "sit"
        case .lick: return "lick"
        case .loaf: return "loaf"
        case .sleep: return "sleep"
        case .jumpUp: return "jumpUp"
        case .jumpDown: return "jumpDown"
        case .play(let toy): return "play:\(toy.kind.rawValue)"
        case .climbCabinet: return "climbCabinet"
        case .beg: return "beg"
        case .sulk: return "sulk"
        case .zoomies: return "zoomies"
        case .visitCursor: return "visitCursor"
        case .gift: return "gift"
        case .visitCat: return "visitCat"
        case .use: return "use"
        case .begWater: return "begWater"
        case .act(let act): return "act:\(act)"
        case .tree(let tc): return "tree:\(tc)"
        case .attraction(let a): return "attraction:\(a.id)"
        }
    }

    func chooseNextActivity(_ now: CFTimeInterval) {
        if isLeaving {                      // 流浪猫要走了：坐着等它消失
            setActivity(.sitting, now, duration: 30)
            return
        }
        var options: [(Double, Choice)]
        let diurnal = diurnalFactors()
        let isCalm = loop?.calmMode == true
        let hour = Calendar.current.component(.hour, from: Date())
        let eval = EmotionEngine.evaluate(
            needs: needs,
            traits: traits,
            quirk: quirk,
            hour: hour,
            recentlyStartled: now < recentlyStartledUntil,
            recentlyPraised: now < recentlyPraisedUntil,
            ownerHabits: ownerHabitsProvider?()
        )
        emotion = eval.emotion
        let bias = eval.bias
        switch surface {
        case .ground:
            // 困了更想睡，精神好就不太睡
            let sleepWeight = stage.sleepiness * (needs.isSleepy ? 4 : (needs.energy > 0.7 ? 0.4 : 1)) * (traits.contains(.sleepy) ? 2 : 1) * diurnal.sleepBias * bias.sleep * (isCalm ? 2.5 : 1)
            options = [( (traits.contains(.lively) ? 42 : 30) * diurnal.activeBias * (isCalm ? 0.25 : 1), .walk), (18, .sit), (12, .lick), (isCalm ? 32 : 8, .loaf), (sleepWeight, .sleep)]
            if !isCalm, now >= nextJumpAllowed || debugFast, let plan = planJumpToFrontWindow() {
                options.append(((debugFast ? 200 : (traits.contains(.timid) ? 7 : 18)) * bias.window, .jumpUp(plan)))
            }
            if !isCalm, let room {
                // 心情越好越爱玩；困的时候不太想玩
                let playWeight = (0.5 + needs.mood) * (needs.isSleepy ? 0.2 : 1) * (traits.contains(.playful) ? 1.8 : 1) * diurnal.activeBias * bias.play
                for toy in room.floorToys where toy.availableForCat && (toy.claimedBy == nil || toy.claimedBy === self) {
                    let memBoost: Double = (toy.kind == lastPlayedToy ? 1.35 : 1.0)
                    let boxBoost: Double = (quirk == .boxObsessed && toy.kind == .box ? 2.2 : 1.0)
                    options.append((toy.kind.interest * 1.2 * playWeight * (toy.kind == favToy ? 2.5 : 1) * memBoost * boxBoost, .play(toy)))   // 最爱的玩具更常玩
                }
                if room.cabinetPlatform != nil && !room.isCabinetOpen {
                    options.append((7 * bias.window, .climbCabinet))
                }
                if needs.level >= 4, cursorTargetX() != nil, let toy = room.floorToys.filter(Self.canCarry).randomElement() {
                    options.append((4 * bias.social, .gift(toy)))
                }
            }
            if !isCalm, let friend = nearestFriend() {
                // 有流浪猫来串门：大家都好奇，更常凑过去（它待不了多久）
                let curious: Double = (isStray || friend.isStray) ? 3 : 1
                options.append(((debugFast ? 80 : (traits.contains(.clingy) ? 18 : 9)) * bias.social * curious, .visitCat(friend)))
            }
            // 饿了 / 渴了：碗里有就自己去，越饿越优先；碗空了就坐着看你
            if let room {
                if wants(room.bowl) { options.append((needs.isHungry ? 70 : (traits.contains(.glutton) ? 24 : 8), .use(room.bowl))) }
                if wants(room.fountain) { options.append((needs.isThirsty ? 70 : 8, .use(room.fountain))) }
                if !isCalm && needs.isHungry && room.bowl.isEmpty { options.append((25, .beg)) }
                if !isCalm && needs.isThirsty && room.fountain.isEmpty { options.append((25, .begWater)) }
            }
            if needs.isGloomy { options.append((20, .sulk)) }
            let lively = traits.contains(.lively), clingy = traits.contains(.clingy)
            if !isCalm && (needs.isHyper || (lively && needs.energy > 0.55)) { options.append(((lively ? 16 : 8) * diurnal.activeBias * bias.play, .zoomies)) }
            if !isCalm && (needs.level >= 2 || clingy), cursorTargetX() != nil { options.append(((clingy ? 18 : 8) * bias.curiosity, .visitCursor)) }
            for (w, act) in idleActs(onGround: true) { options.append((w, .act(act))) }
            for (w, c) in treeOptionsOnGround() { options.append((w, .tree(c))) }
            if let nap = homeNapSpot() { options.append((sleepWeight * 1.5, .attraction(nap))) }   // 困了回小房子睡
            if !isCalm, let room {
                for a in room.attractions { options.append((a.weight * bias.curiosity, .attraction(a))) }
            }
        case .tree(let id, _):
            if inCondo {
                options = treeOptionsOnTree().map { ($0.0, .tree($0.1)) }
            } else {
                let cozy = id == CatTree.hammockID || treeSpot?.kind == .bed
                options = [(14, .sit), (22, .loaf), (10, .lick), (stage.sleepiness * (cozy ? 8 : 2) * diurnal.sleepBias, .sleep)]
                for (w, act) in idleActs(onGround: false) { options.append((w, .act(act))) }
                for (w, c) in treeOptionsOnTree() { options.append((w, .tree(c))) }
            }
        case .window(let wid, _):
            options = [(20, .sit), (30, .loaf), (12, .lick), (stage.sleepiness * 2 * diurnal.sleepBias, .sleep), (16, .jumpDown)]
            if now >= nextJumpAllowed || debugFast, let hop = planJumpToOtherWindow(excluding: wid) {
                options.append((10, .jumpUp(hop)))
            }
            for (w, act) in idleActs(onGround: false) { options.append((w, .act(act))) }
            if room?.treats.freeStick != nil { options.append((300, .jumpDown)) }     // 地上有猫条：赶紧下去
        case .cabinet:
            options = [(20, .sit), (30, .loaf), (12, .lick), (stage.sleepiness * 2 * diurnal.sleepBias, .sleep), (18, .jumpDown)]
            for (w, act) in idleActs(onGround: false) { options.append((w, .act(act))) }
            if room?.treats.freeStick != nil { options.append((300, .jumpDown)) }
        }

        // 整理模式：大家都回小房子安静待着，只有饿了 / 渴了才出来一趟（见 NeatMode.swift）
        let urgent = options.filter { w, c in
            if case .use = c { return w >= 70 }
            return false
        }
        if neatNestX() != nil, case .ground = surface, !urgent.isEmpty {
            options = urgent
        } else if let spot = neatNestX() {
            switch surface {
            case .ground: options = [(1, .attraction(Attraction(id: Self.homeNapID, x: spot, kind: .nap, weight: 0)))]
            case .tree: options = [(1, .tree(inCondo ? .leaveCondo : .down))]
            default: options = [(1, .jumpDown)]
            }
        }

        // Anti-repetition decay for non-urgent choices
        let adjusted = options.map { (weight, choice) -> (Double, Choice) in
            let key = choiceKey(for: choice)
            switch choice {
            case .beg, .begWater, .use: return (weight, choice)
            default:
                return (recentChoices.contains(key) ? weight * 0.25 : weight, choice)
            }
        }
        let chosen = pick(adjusted)
        let key = choiceKey(for: chosen)
        recentChoices.append(key)
        if recentChoices.count > 3 { recentChoices.removeFirst() }

        switch chosen {
        case .walk:
            startWalking(now)
        case .sit:
            if Double.random(in: 0..<1) < 0.3 { facingLeft.toggle() }
            setActivity(.sitting, now, duration: .random(in: 4...10))
        case .lick:
            setActivity(.licking, now, duration: .random(in: 3...6))
        case .loaf:
            setActivity(.loafing, now, duration: .random(in: 6...16))
        case .sleep:
            setActivity(.sleeping, now, duration: sleepDuration())
        case .jumpUp(let plan):
            beginJumpUp(plan, now)
        case .jumpDown:
            crouch(for: planJumpDown(), now)
        case .play(let toy):
            startPlay(with: toy, now)
        case .climbCabinet:
            beginClimbCabinet(now)
        case .beg:
            beg(now)
        case .sulk:
            sulk(now)
        case .zoomies:
            startZoomies(now)
        case .visitCursor:
            visitCursor(now)
        case .gift(let toy):
            startGift(toy, now)
        case .visitCat(let friend):
            visitCat(friend, now)
        case .use(let station):
            goUse(station, now)
        case .begWater:
            beg(now, for: .water)
        case .act(let act):
            startAct(act, now)
        case .tree(let c):
            doTree(c, now)
        case .attraction(let a):
            visitAttraction(a, now)
        }
    }

    // MARK: - 爬柜子

    /// 柜子在旁边就直接跳上去，远的话先走过去
    func beginClimbCabinet(_ now: CFTimeInterval) {
        guard let plat = room?.cabinetPlatform else { return }
        let mid = (plat.minX + plat.maxX) / 2
        if abs(mid - pos.x) > 150 {
            pendingClimb = true
            walk(to: plat.maxX + 50, now)
        } else {
            Log.debug("跳上柜子")
            crouch(for: JumpPlan(target: CGPoint(x: mid + .random(in: -4...4), y: plat.y), windowID: nil, apexExtra: 25), now)
        }
    }

    /// 一件事的时间到了
    func finishActivity(_ now: CFTimeInterval) {
        if activity == .eating {
            if let s = usingStation { finishUsing(s) } else if let k = kibble { finishKibble(k, now) }
            spawnHearts(2)
            setActivity(.licking, now, duration: .random(in: 3...5))   // 吃完舔舔嘴
            return
        }
        if activity == .treating {
            finishTreat(now)
            return
        }
        if activity == .acting(.wiggle), case .ground = surface {      // 扭完屁股：扑出去
            pounceForward(now)
            return
        }
        if !actQueue.isEmpty {                                         // 还有排着队的小动作
            startAct(actQueue.removeFirst(), now)
            return
        }
        if activity == .sleeping, !inCondo, Double.random(in: 0..<1) < 0.75 {    // 睡醒了：伸个懒腰，再打个哈欠
            actQueue = [.yawn]
            startAct(.stretch, now)
            return
        }
        chooseNextActivity(now)
    }

    private func pick(_ options: [(Double, Choice)]) -> Choice {
        let total = options.reduce(0) { $0 + max(0, $1.0) }
        var r = Double.random(in: 0..<max(total, 0.0001))
        for (weight, choice) in options {
            r -= max(0, weight)
            if r < 0 { return choice }
        }
        return options[options.count - 1].1
    }

    private func sleepDuration() -> Double {
        switch stage {
        case .kitten: return .random(in: 40...120)
        case .young: return .random(in: 30...90)
        case .adult: return .random(in: 30...80)
        }
    }

    // MARK: - 走路

    func startWalking(_ now: CFTimeInterval) {
        // Multi-display: occasionally wander onto an adjacent screen when not hungry/thirsty/sleepy
        if NSScreen.screens.count > 1,
           let curScreen = screenUnder(pos),
           !needs.isHungry, !needs.isThirsty, !needs.isSleepy,
           Double.random(in: 0..<1) < 0.12 {
            let right = Bool.random()
            if let adj = Terrain.adjacentScreen(from: curScreen.frame, screens: NSScreen.screens.map(\.frame), movingRight: right),
               let targetScreen = NSScreen.screens.first(where: { $0.frame == adj }) {
                let adjTerrain = terrain(targetScreen)
                let adjRange = adjTerrain.walkRange(halfWidth: halfWidth)
                let tx = CGFloat.random(in: adjRange)
                pos.y = adjTerrain.groundY
                walkUnclamped(to: tx, now)
                return
            }
        }
        // 主界面只在 Dock 上方走，全屏时整条屏幕底边都能走
        let range = currentTerrain.walkRange(halfWidth: halfWidth)
        guard range.upperBound - range.lowerBound > 20 else {
            setActivity(.sitting, now, duration: 5)
            return
        }
        var target = pos.x + (Bool.random() ? 1 : -1) * CGFloat.random(in: 60...360)
        if !range.contains(target) { target = 2 * pos.x - target }   // 要撞墙了就往反方向走
        walk(to: target, now)
    }

    private func walkUnclamped(to x: CGFloat, _ now: CFTimeInterval) {
        pendingStation?.user = nil
        pendingStation = nil
        pendingTreat = nil
        pendingTreeWalk = false
        pendingScratch = false
        pendingVisit = false
        pendingAttraction = nil
        pendingFriend = nil
        pendingClimb = false
        pendingJumpWindow = nil
        pendingLaunch = nil
        facingLeft = x < pos.x
        setActivity(.walking(targetX: x), now)
        activityEnd = now + Double(abs(x - pos.x) / stage.walkSpeed) * 1.3 + 2
    }

    func walk(to x: CGFloat, _ now: CFTimeInterval) {
        pendingStation?.user = nil
        pendingStation = nil
        pendingTreat = nil
        pendingTreeWalk = false
        pendingScratch = false
        pendingVisit = false
        pendingAttraction = nil
        pendingFriend = nil
        pendingClimb = false
        pendingJumpWindow = nil
        pendingLaunch = nil
        let range = currentTerrain.walkRange(halfWidth: halfWidth)
        let tx = clamp(x, range.lowerBound, range.upperBound)
        facingLeft = tx < pos.x
        setActivity(.walking(targetX: tx), now)
        // 走路的时限不受加速模式影响；乘 1.3 是因为饿着的时候走得慢，不然远路会走不到
        activityEnd = now + Double(abs(tx - pos.x) / stage.walkSpeed) * 1.3 + 2
    }

    func stepWalking(targetX: CGFloat, dt: CGFloat, now: CFTimeInterval) {
        guard keepOnGround(now) else { return }
        let dx = targetX - pos.x
        // 疯跑时 3 倍速；饿着的时候走得慢一点
        let stepLength = stage.walkSpeed * dt * (zoomiesLeft > 0 ? 3 : (needs.isHungry ? 0.85 : 1))
        if abs(dx) <= stepLength {
            pos.x = targetX
            arrived(now)
        } else {
            facingLeft = dx < 0
            pos.x += dx > 0 ? stepLength : -stepLength
            if now >= activityEnd { arrived(now) }       // 走太久了（被墙挡住之类），算了
        }
    }

    private func arrived(_ now: CFTimeInterval) {
        if zoomiesLeft > 0 {
            zoomiesLeft -= 1
            if zoomiesLeft > 0 {
                zoomNext(now)
                return
            }
        }
        if let stick = pendingTreat {
            pendingTreat = nil
            arriveAtTreat(stick, now)
            return
        }
        if let station = pendingStation {
            pendingStation = nil
            startUsing(station, now)
            return
        }
        if pendingVisit {
            pendingVisit = false
            arrivedAtCursor(now)
            return
        }
        if let a = pendingAttraction {
            pendingAttraction = nil
            arrivedAtAttraction(a, now)
            return
        }
        if let friend = pendingFriend {
            pendingFriend = nil
            nuzzle(friend, now)
            return
        }
        if pendingClimb {
            pendingClimb = false
            beginClimbCabinet(now)
            return
        }
        if pendingTreeWalk {
            pendingTreeWalk = false
            arrivedAtTree(now)
            return
        }
        if pendingScratch {
            pendingScratch = false
            arrivedAtPost(now)
            return
        }
        if let wid = pendingJumpWindow {
            pendingJumpWindow = nil
            if let plan = planJump(toWindowID: wid), abs(plan.target.x - pos.x) <= Physics.maxJumpDistance * 1.3 {
                crouch(for: plan, now)
                return
            }
        }
        if Bool.random() {
            setActivity(.sitting, now, duration: .random(in: 3...7))
        } else {
            chooseNextActivity(now)
        }
    }

    // MARK: - 跳

    private func beginJumpUp(_ plan: JumpPlan, _ now: CFTimeInterval) {
        nextJumpAllowed = now + .random(in: 20...45)
        let dx = plan.target.x - pos.x
        if abs(dx) > Physics.maxJumpDistance, let wid = plan.windowID {
            pendingJumpWindow = wid
            let standoff = Physics.maxJumpDistance * 0.5
            Log.debug("窗口太远，先走过去")
            walk(to: plan.target.x - (dx > 0 ? standoff : -standoff), now)
        } else {
            crouch(for: plan, now)
        }
    }

    func crouch(for plan: JumpPlan, _ now: CFTimeInterval) {
        pendingLaunch = plan
        if abs(plan.target.x - pos.x) > 2 { facingLeft = plan.target.x < pos.x }
        setActivity(.crouching, now, duration: 0.35)
    }

    /// 最前面的普通窗口能不能跳上去？能的话给出落点
    func planJumpToFrontWindow() -> JumpPlan? {
        let list = WindowScanner.visibleWindows()
        guard let i = list.firstIndex(where: { $0.isNormal }), list[i].canBePerch else { return nil }
        return planJump(to: list[i], index: i, in: list)
    }

    func planJumpToOtherWindow(excluding currentID: CGWindowID) -> JumpPlan? {
        let list = WindowScanner.visibleWindows()
        for (i, w) in list.enumerated() where w.isNormal && w.canBePerch && w.id != currentID {
            if let plan = planJump(to: w, index: i, in: list),
               abs(plan.target.x - pos.x) <= 320,
               abs(plan.target.y - pos.y) <= maxJumpHeight {
                return plan
            }
        }
        return nil
    }

    func planJump(toWindowID id: CGWindowID) -> JumpPlan? {
        let list = WindowScanner.visibleWindows()
        guard let i = list.firstIndex(where: { $0.id == id }), list[i].canBePerch else { return nil }
        return planJump(to: list[i], index: i, in: list)
    }

    private func planJump(to w: WindowInfo, index: Int, in list: [WindowInfo]) -> JumpPlan? {
        guard let vf = screenUnder(pos)?.visibleFrame else { return nil }
        let top = w.frame.maxY
        guard top > vf.minY + 60, top + catHeight <= vf.maxY else { return nil }   // 太矮不值得跳 / 太高会钻进菜单栏
        guard let perchRange = Terrain.safePerchRange(windowFrame: w.frame, visibleFrame: vf, halfWidth: halfWidth) else { return nil }
        // 随机试几个落点，挑没被别的窗口挡住、离猫最近的
        var bestX: CGFloat?
        for _ in 0..<8 {
            let x = CGFloat.random(in: perchRange)
            if WindowScanner.isCovered(CGPoint(x: x, y: top - 3), before: index, in: list) { continue }
            if bestX == nil || abs(x - pos.x) < abs(bestX! - pos.x) { bestX = x }
        }
        guard let x = bestX else { return nil }
        return JumpPlan(target: CGPoint(x: x, y: top), windowID: w.id, apexExtra: .random(in: 30...60))
    }

    func planJumpDown() -> JumpPlan {
        skipPerchesDuringFall = true
        let t = currentTerrain
        let range = t.walkRange(halfWidth: halfWidth)
        var dir: CGFloat = facingLeft ? -1 : 1
        if Bool.random() { dir = -dir }
        if case .cabinet = surface { dir = 1 }          // 柜子在最左边，往右跳
        var tx = pos.x + dir * CGFloat.random(in: 80...200)
        if !range.contains(tx) { tx = pos.x - dir * CGFloat.random(in: 80...200) }
        tx = clamp(tx, range.lowerBound, range.upperBound)
        return JumpPlan(target: CGPoint(x: tx, y: t.groundY), windowID: nil, apexExtra: .random(in: 20...40))
    }

    // MARK: - 落地、吃饭、被摸

    func didLand(_ now: CFTimeInterval) {
        defer { wasDragged = false }
        vel = .zero
        ignoreWindowID = nil
        ignoreTreeSpot = nil
        skipPerchesDuringFall = false
        if dizzy {                              // 被甩晕了：坐着冒星星
            dizzy = false
            Log.debug("被甩晕了")
            happyUntil = now + 3.5
            setActivity(.sitting, now, duration: 3.5)
            think(.sparkle, for: 3.5, now, every: 0.35)
            return
        }
        if play != nil {                        // 玩到一半（扑、跳、从窗口下来）落地了：接着玩
            playLanded(now)
            return
        }
        if case .tree(let id, _) = surface {    // 落在猫爬架上
            landedOnTree(id, now)
            return
        }
        if debugSleepOnLand {
            debugSleepOnLand = false
            setActivity(.sleeping, now, duration: 600)
            return
        }
        switch surface {
        case .ground where wasDragged && traits.contains(.timid):
            hideAfterScare(now)                                         // 胆小：被放下之后躲起来
        case .window where needs.level >= 5 && Bool.random():
            onEvent?(.sleptOnWindow)
            setActivity(.sleeping, now, duration: .random(in: 30...80)) // 亲密度 5 级：在你用的窗口上睡觉
        case .tree:
            break
        case .window, .cabinet:
            setActivity(.loafing, now, duration: .random(in: 6...14))   // 跳上窗口 / 柜子：趴着
        case .ground:
            setActivity(.sitting, now, duration: .random(in: 1.5...4))
        }
    }

    func petted(_ now: CFTimeInterval) {
        spawnHearts(3)
        wasPetted(now)
        zoomiesLeft = 0
        pendingVisit = false
        pendingAttraction = nil
        pendingFriend = nil
        pendingStation?.user = nil
        pendingStation = nil
        skipPerchesDuringFall = false
        happyUntil = now + 1.2              // 眯眼笑一下
        switch activity {
        case .sleeping:
            if needs.energy < 0.75 && Double.random(in: 0..<1) < 0.65 {
                happyUntil = now + 1.5
                activityEnd = max(activityEnd, now + 4)
            } else {
                cleanupPlay()
                pendingClimb = false
                pendingLaunch = nil
                pendingJumpWindow = nil
                treeGoal = nil
                pendingTreeWalk = false
                pendingScratch = false
                wantsCondo = false
                usingStation?.user = nil
                usingStation = nil
                setActivity(.sitting, now, duration: .random(in: 3...6))
            }
        case .walking, .crouching:
            cleanupPlay()
            pendingClimb = false
            pendingLaunch = nil
            pendingJumpWindow = nil
            treeGoal = nil
            pendingTreeWalk = false
            pendingScratch = false
            wantsCondo = false
            usingStation?.user = nil
            usingStation = nil
            setActivity(.sitting, now, duration: .random(in: 3...6))
        case .airborne, .dragged:
            break
        default:
            activityEnd = max(activityEnd, now + 2)
        }
    }

    func beginDrag(_ now: CFTimeInterval) {
        zoomiesLeft = 0
        pendingVisit = false
        pendingAttraction = nil
        pendingFriend = nil
        pendingStation?.user = nil
        pendingStation = nil
        usingStation?.user = nil
        usingStation = nil
        skipPerchesDuringFall = false
        actQueue.removeAll()
        wasDragged = true
        ignoreTreeSpot = nil
        treeGoal = nil
        pendingTreeWalk = false
        pendingScratch = false
        wantsCondo = false
        cleanupPlay()                           // 叼着的玩具掉下来，从箱子里被拎出来
        pendingClimb = false
        pendingLaunch = nil
        pendingJumpWindow = nil
        vel = .zero
        setActivity(.dragged, now)
    }

    /// 松手：带一点甩出去的惯性往下掉
    func release(throwVelocity v: CGVector, _ now: CFTimeInterval) {
        vel = v
        if abs(vel.dx) > 20 { facingLeft = vel.dx < 0 }
        startFalling(ignoring: nil, now, keepVelocity: true)
    }
}
