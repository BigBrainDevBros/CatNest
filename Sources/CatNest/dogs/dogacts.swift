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

/// --debug-dog-acts：狗把每个动作轮流做一遍（每个几秒），方便用眼睛检查
enum DogDebug {
    static let flag = "--debug-dog-acts"

    /// 调试轮播时每个动作做几秒
    static func seconds(_ act: Dog.Act) -> Double {
        switch act {
        case .inHouse: return 5
        case .sleep, .cuddle, .lie, .rollOver, .howl: return 3.5
        default: return 3
        }
    }
}

/// 挑下一件事时要知道的周围情况（拆成一个结构体，测试时可以直接填）
struct DogChoiceContext {
    var toyNearby = false           // 地上有能玩的球 / 毛线球
    var fountainFree = false        // 饮水机没有猫在用
    var bowlFree = false            // 猫碗没有猫在用
    var catNearby = false           // 附近有猫可以打招呼
    var houseFree = false           // 有狗窝、还住得下
    var justRan = false             // 刚刚跑过（会想喝水）
}

/// 狗的"脑子"：挑下一件事、跑差事（玩具、喝水、狗窝、找猫）、注意周围发生的事
extension Dog {

    // MARK: - 挑下一件事

    /// 这件事做完了，结合情绪、性格与需求挑下一件
    func decide(_ now: CFTimeInterval, lo: CGFloat, hi: CGFloat) {
        let hour = Calendar.current.component(.hour, from: Date())
        let eval = DogEmotionEngine.evaluate(needs: needs, mood: mood, traits: traits, hour: hour)
        emotion = eval.emotion
        let bias = eval.bias
        let isCalm = room.loop?.calmMode == true

        let m = NSEvent.mouseLocation
        let mouseNear = abs(m.x - pos.x) < 100 && m.y > pos.y - 20 && m.y < pos.y + 130

        if room.neatMode, !isVisitor {
            neatDecide(now)
            return
        }

        // 安静模式：只趴着、睡觉、依偎，困了就回狗窝
        if isCalm {
            if needs.isTired, usableHouse() != nil, Double.random(in: 0..<1) < 0.5 {
                begin(.inHouse, now)
                return
            }
            let calmChoices: [(Double, Act)] = [(35, .lie), (30, .sleep), (25, .cuddle), (10, .sit), (4, .yawn)]
            let picked = pickWeighted(calmChoices)
            let long = picked == .sleep || picked == .cuddle
            let d: Double = long ? .random(in: 18...35) : .random(in: 6...12)
            begin(picked, now, duration: picked == .yawn ? 1.6 : d)
            return
        }

        // 想出门：叼着绳子坐着等，偶尔叫一声
        if wantsWalk {
            if mouseNear { facingLeft = m.x < pos.x }
            if act != .bark && Double.random(in: 0..<1) < 0.2 {
                set(.bark, now, 1.2)
                emitNote()
            } else {
                set(.leash, now, .random(in: 5...9))
            }
            return
        }

        // 困了，狗窝住不下：去狗垫上睡
        if needs.isTired, usableHouse() == nil, let x = bedSpot(), Double.random(in: 0..<1) < 0.6 {
            remember(.sleep)
            restAt(x, now)
            return
        }

        // 困了，又有狗窝：回窝里睡
        if needs.isTired, usableHouse() != nil, Double.random(in: 0..<1) < 0.6 {
            remember(.inHouse)
            begin(.inHouse, now)
            return
        }

        // 鼠标就在旁边：好奇歪头、坐下摇尾巴，小吃货会坐起来讨吃的
        if mouseNear && Double.random(in: 0..<1) < (traits.contains(.loyal) ? 0.6 : 0.4) {
            facingLeft = m.x < pos.x
            let greedy = traits.contains(.foodie) || needs.isHungry
            if greedy && Double.random(in: 0..<1) < 0.5 {
                set(.beg, now, .random(in: 3...4.5))
            } else if traits.contains(.curious) || traits.contains(.goofy) {
                set(.headTilt, now, .random(in: 2.2...3.5))
            } else if Bool.random() {
                set(.wagSit, now, .random(in: 3...5))
            } else {
                set(.sit, now, .random(in: 3...5))
            }
            return
        }

        nudgeChain = 0
        var options = Self.choiceWeights(needs: needs, traits: traits, bias: bias, learned: learnedTricks,
                                         breed: look.breed, hour: hour, context: choiceContext())
        // 最近做过的事，权重打折（别老重复）
        options = options.map { (w, a) in (recentActs.contains(a) ? w * 0.28 : w, a) }
        let chosen = pickWeighted(options)
        remember(chosen)
        begin(chosen, now)
    }

    /// 记下最近做过的事（反重复用）
    func remember(_ a: Act) {
        recentActs.append(a)
        if recentActs.count > 4 { recentActs.removeFirst() }
    }

    /// 现在周围有什么（玩具、饮水机、猫、狗窝）
    func choiceContext() -> DogChoiceContext {
        var c = DogChoiceContext()
        c.toyNearby = pickToy() != nil
        c.fountainFree = !stationBusy(room.fountain)
        c.bowlFree = !stationBusy(room.bowl)
        c.catNearby = pickCat(within: 520) != nil
        c.houseFree = usableHouse() != nil
        c.justRan = recentActs.contains(.run) || recentActs.contains(.zoomies)
        return c
    }

    /// 每件事的权重（纯函数，方便测试）。数越大越容易被挑中
    static func choiceWeights(needs: DogNeeds, traits: Set<DogTrait>, bias: DogDecisionBias,
                              learned: Set<DogTrick>, breed: DogBreed, hour: Int,
                              context: DogChoiceContext) -> [(Double, Act)] {
        let goofy = traits.contains(.goofy)
        let energetic = traits.contains(.energetic)
        let snuggly = goofy || traits.contains(.cuddly)
        let gentle = traits.contains(.cuddly) || traits.contains(.gentle)
        let tiredBoost: Double = needs.isTired ? 2.6 : 1.0
        let hyperBoost: Double = needs.isHyper ? 1.8 : 1.0

        // 原来就有的动作
        var list: [(Double, Act)] = []
        list.append((24 * bias.play, .walk))
        list.append((15, .sit))
        list.append((12 * bias.rest, .lie))
        list.append((10 * bias.rest * tiredBoost, .sleep))
        list.append((9 * bias.curiosity, .sniff))
        list.append((7 * bias.rest, .stretch))
        list.append((8 * bias.curiosity, .headTilt))
        list.append((9 * bias.play, .playBow))
        list.append((7 * bias.play * (snuggly ? 1.7 : 1.0), .bellyUp))
        list.append((6 * bias.curiosity * (traits.contains(.curious) || energetic ? 1.6 : 1.0), .dig))
        list.append((6 * bias.play * hyperBoost, .run))
        list.append((5 * bias.trick * (learned.contains(.spin) ? 1.5 : 0.4), .spin))
        list.append((4 * bias.trick * (learned.contains(.paw) ? 1.6 : 0.2), .trickPaw))
        list.append((5 * bias.rest * (gentle ? 1.6 : 1.0), .cuddle))

        // 新动作：小习惯
        let itchy: Double = needs.needsBrush ? 2.2 : 1.0
        list.append((5 * bias.rest * (needs.energy < 0.4 ? 2.0 : 1.0), .yawn))
        list.append((5 * itchy, .scratch))
        list.append((4 * itchy, .shake))
        list.append((2.5, .sneeze))
        list.append((7 * bias.social, .wagSit))

        // 新动作：玩
        let canZoom = needs.energy > 0.5
        list.append((5 * bias.play * (snuggly ? 1.5 : 1.0), .rollOver))
        list.append((4 * bias.play * (goofy ? 2.0 : (energetic ? 1.5 : 1.0)) * hyperBoost, .chaseTail))
        list.append((canZoom ? 4 * bias.play * (needs.isHyper ? 2.2 : 0.6) * (energetic ? 1.6 : 1.0) : 0, .zoomies))

        // 嚎叫：哈士奇特别爱嚎，傍晚和夜里更多
        let howlBase: Double = breed == .husky ? 7 : 1
        let evening: Double = hour >= 18 || hour < 5 ? 1.5 : 1.0
        list.append((howlBase * evening, .howl))

        // 新动作：跟家里的东西、猫互动
        list.append((context.toyNearby ? 10 * bias.play : 0, .nudge))
        list.append((context.toyNearby ? 4 * bias.play * (traits.contains(.loyal) ? 1.6 : 1.0) : 0, .carry))
        list.append((context.fountainFree ? 5 * (context.justRan ? 2.2 : 1.0) : 0, .drink))
        let hungry: Double = needs.isHungry ? 3.0 : 1.0
        list.append((context.bowlFree ? 3 * hungry * (traits.contains(.foodie) ? 1.8 : 1.0) : 0, .sniffBowl))
        list.append((context.catNearby ? 6 * bias.social : 0, .greet))
        let sleepy: Double = needs.isTired ? 3.0 : 1.0
        list.append((context.houseFree && needs.energy < 0.45 ? 8 * bias.rest * sleepy : 0, .inHouse))
        return list
    }

    func pickWeighted(_ options: [(Double, Act)]) -> Act {
        let total = options.reduce(0.0) { $0 + max(0, $1.0) }
        var r = Double.random(in: 0..<max(total, 0.0001))
        for (w, a) in options {
            r -= max(0, w)
            if r < 0 { return a }
        }
        return options.last?.1 ?? .stand
    }

    // MARK: - 开始做一件事

    /// 每个动作平时做多久（秒）
    static func defaultDuration(_ a: Act) -> Double {
        switch a {
        case .stand: return .random(in: 1.5...3)
        case .sit: return .random(in: 4...8)
        case .lie: return .random(in: 6...12)
        case .sleep: return .random(in: 18...40)
        case .cuddle: return .random(in: 14...28)
        case .sniff, .sniffBowl: return .random(in: 2.2...3.5)
        case .hop: return 0.9
        case .bark: return 1.2
        case .leash: return .random(in: 5...9)
        case .playBow: return 2.2
        case .bellyUp: return 3.6
        case .headTilt: return 2.4
        case .stretch: return 2.5
        case .spin: return 1.8
        case .dig: return 2.6
        case .trickPaw: return 2.4
        case .yawn: return 1.6
        case .scratch: return .random(in: 2.2...3.2)
        case .shake: return 1.1
        case .sneeze: return 1.1
        case .rollOver: return 2.6
        case .chaseTail: return .random(in: 2.2...3.2)
        case .wagSit: return .random(in: 3...5)
        case .howl: return 3.0
        case .pant: return .random(in: 2.5...4)
        case .beg: return .random(in: 3...5)
        case .nudge: return 1.3
        case .drink: return .random(in: 3...5)
        case .follow: return .random(in: 4...7)
        case .dragged: return 2.5
        case .inHouse: return .random(in: 60...150)
        case .walk, .run, .zoomies, .carry, .greet, .falling: return 30
        }
    }

    /// 开始做一件事。挑中的、排队的、调试轮播的都从这里开始
    func begin(_ a: Act, _ now: CFTimeInterval, duration: Double? = nil) {
        let (lo, hi) = walkRange(lastFloor)
        let d = duration ?? Self.defaultDuration(a)
        switch a {
        case .walk:
            walk(to: .random(in: lo...hi), then: .stand, now)
        case .run:
            walk(to: .random(in: lo...hi), then: Bool.random() ? .playBow : .hop, now, run: true)
            if Double.random(in: 0..<1) < 0.4 { queue.append((.pant, 3)) }
        case .zoomies:
            zoomLaps = Int.random(in: 3...5)
            spawnSparkles(2)
            nextZoomLap(now)
        case .bark:
            set(.bark, now, d)
            emitNote()
        case .playBow, .dig:
            set(a, now, d)
            spawnSparkles(1)
        case .spin:
            set(.spin, now, d)
            spawnSparkles(2)
        case .trickPaw, .wagSit:
            set(a, now, d)
            spawnHearts(1)
        case .shake:
            set(.shake, now, d)
            spawnDrops(4)
        case .sneeze:
            set(.sneeze, now, d)
            sneezed = false
        case .howl:
            set(.howl, now, d)
            nextHowlNoteAt = now + 0.5
        case .nudge, .carry:
            // 刚拱出去的玩具：不管它还在不在滚，追上去
            let chasing = chaseToy.flatMap { toyUsable($0) ? $0 : nil }
            chaseToy = nil
            if let toy = chasing ?? pickToy() {
                goToToy(toy, now, carry: a == .carry, run: chasing != nil)
            } else if a == .carry {
                // 没有玩具（调试时）：也叼着空气走一圈
                targetX = .random(in: lo...hi)
                set(.carry, now, 30)
                facingLeft = (targetX ?? pos.x) < pos.x
            } else {
                set(.nudge, now, d)
            }
        case .drink:
            goToStation(room.fountain, errand: .drink, pose: .drink, now)
        case .sniffBowl:
            goToStation(room.bowl, errand: .bowl, pose: .sniff, now)
        case .follow:
            followMoving = false
            set(.follow, now, d)
        case .greet:
            let range: CGFloat = debugCycleActs ? 100_000 : 520
            if let cat = pickCat(within: range) { goGreet(cat, now) } else { set(.sniff, now, 2.5) }
        case .inHouse:
            if let h = usableHouse() {
                goToHouse(h, now)
            } else if debugCycleActs {
                finish(now)                 // 没买狗窝：调试时跳过这个
            } else {
                set(.sleep, now, Self.defaultDuration(.sleep))
            }
        case .dragged:
            // 只有调试轮播会走到这里：原地"提起来"一会儿再放下
            pos.y = lastFloor.y + 40 * ps
            set(.dragged, now, d)
        case .falling:
            pos.y = lastFloor.y + 50 * ps
            startFall(now)
        default:
            set(a, now, d)
        }
    }

    // MARK: - 调试轮播

    /// --debug-dog-acts：按顺序换到下一个动作
    func debugNext(_ now: CFTimeInterval, lo: CGFloat, hi: CGFloat) {
        let all = Act.allCases
        debugIndex = (debugIndex + 1) % all.count
        let a = all[debugIndex]
        Log.debug("\(name) 演示动作 \(debugIndex + 1)/\(all.count)：\(a)")
        interrupt()
        spawnSparkles(1)
        begin(a, now, duration: DogDebug.seconds(a))
    }

    // MARK: - 原地动作里的小事件

    /// 原地动作每帧要做的事：拱玩具、打喷嚏冒星星、嚎叫冒音符、给来喝水的猫让位
    func stepInPlace(_ now: CFTimeInterval) {
        let t = now - actStart
        switch act {
        case .nudge:
            if !nudged && t > 0.45 { pushNudgedToy(now) }
        case .sneeze:
            if !sneezed && t > 0.6 {
                sneezed = true
                spawnSparkles(2)
            }
        case .howl:
            if now >= nextHowlNoteAt {
                nextHowlNoteAt = now + 0.8
                emitNote()
            }
        case .drink:
            if stationBusy(room.fountain) { actUntil = min(actUntil, now) }      // 有猫要喝水：让开
        case .sniffBowl:
            if stationBusy(room.bowl) { actUntil = min(actUntil, now) }
        default:
            break
        }
    }

    // MARK: - 疯跑

    /// 疯跑的下一趟：往活动范围的另一头冲；跑完了就喘气
    func nextZoomLap(_ now: CFTimeInterval) {
        let (lo, hi) = walkRange(lastFloor)
        guard zoomLaps > 0, hi - lo > 80 else {
            zoomLaps = 0
            set(.pant, now, .random(in: 2.5...4))
            if Bool.random() { queue = [(.shake, 1.1)] }
            return
        }
        zoomLaps -= 1
        let span = min(hi - lo, 520)
        let goRight = pos.x < (lo + hi) / 2
        let x = goRight ? min(hi, pos.x + span) : max(lo, pos.x - span)
        targetX = x
        set(.zoomies, now, 30)
        facingLeft = x < pos.x
    }

    // MARK: - 玩具

    /// 狗玩得动的玩具（嘴能叼、鼻子能拱的小东西）
    static let dogToyKinds: Set<ToyKind> = [.yarn, .bell, .fish, .mouse]

    /// 这个玩具现在能不能玩（没被猫占着、在地上、没在乱滚）
    func toyUsable(_ toy: Toy) -> Bool {
        guard Self.dogToyKinds.contains(toy.kind), toy.isOnFloor, !toy.occupied else { return false }
        return toy.claimedBy == nil
    }

    /// 离得最近、能玩的玩具
    func pickToy() -> Toy? {
        let (lo, hi) = walkRange(lastFloor)
        var best: Toy?
        var bestDX = CGFloat.greatestFiniteMagnitude
        for toy in room.floorToys where toyUsable(toy) && toy.onGround {
            let x: CGFloat = toy.pos.x
            guard abs(toy.vel.dx) < 40, x > lo - 40, x < hi + 40 else { continue }
            let dx: CGFloat = abs(x - pos.x)
            if dx < bestDX {
                best = toy
                bestDX = dx
            }
        }
        return best
    }

    /// 嘴离脚底中心有多远（朝右时，点）
    func mouthReach(_ pose: DogPose) -> CGFloat {
        let m = book.sprite(DogKey(pose: pose)).mouth
        return (m.x - CGFloat(DogArtist.centerX)) * ps
    }

    /// 走到哪里鼻子正好碰到玩具
    func toyApproachX(_ toy: Toy) -> CGFloat {
        let reach = mouthReach(.nudge)
        return toy.pos.x >= pos.x ? toy.pos.x - reach : toy.pos.x + reach
    }

    func goToToy(_ toy: Toy, _ now: CFTimeInterval, carry: Bool, run: Bool = false) {
        errand = .toy(toy)
        wantsCarry = carry
        let x = toyApproachX(toy)
        targetX = x
        let far = abs(x - pos.x) > 260
        set(far || run ? .run : .walk, now, 30)
        facingLeft = x < pos.x
    }

    /// 拱到玩具上的那一下：球和毛线球滚得远，别的蹭一蹭
    private func pushNudgedToy(_ now: CFTimeInterval) {
        nudged = true
        guard let toy = nudgeToy, toyUsable(toy), abs(toy.pos.x - pos.x) < 100 else { return }
        let dir: CGFloat = facingLeft ? -1 : 1
        switch toy.kind {
        case .yarn, .bell:
            toy.push(vx: dir * .random(in: 120...220), vy: 30)
        case .mouse:
            toy.push(vx: dir * 80, vy: 60)
            if Double.random(in: 0..<1) < 0.3 { toy.activate(now) }
        default:
            toy.push(vx: dir * 70, vy: 70)
        }
        needs.playSession(amount: 0.05)
        mood = min(1, mood + 0.02)
        // 追过去再拱一次，或者高兴地鞠个躬
        if nudgeChain < 2 && Double.random(in: 0..<1) < 0.55 {
            nudgeChain += 1
            chaseToy = toy
            queue = [(.nudge, 0)]
        } else {
            nudgeChain = 0
            queue = [(Bool.random() ? .playBow : .wagSit, 2.2)]
        }
    }

    /// 把玩具叼起来，送到鼠标旁边
    private func startCarry(_ toy: Toy, _ now: CFTimeInterval) {
        let (lo, hi) = walkRange(lastFloor)
        set(.carry, now, 30)
        toy.pickUpByCat()
        carried = toy
        let m = NSEvent.mouseLocation
        let near = m.y < lastFloor.y + 400 && m.y > lastFloor.y - 100 && m.x > lo - 200 && m.x < hi + 200
        let goal: CGFloat = near ? m.x + (m.x > pos.x ? -30 : 30) : .random(in: lo...hi)
        let x = min(max(goal, lo), hi)
        targetX = x
        facingLeft = x < pos.x
        spawnSparkles(1)
    }

    /// 送到了：放下玩具，摇着尾巴看着你
    func finishCarry(_ now: CFTimeInterval) {
        let m = NSEvent.mouseLocation
        if abs(m.x - pos.x) < 200 { facingLeft = m.x < pos.x }
        set(.wagSit, now, .random(in: 2.5...4))         // set 会把玩具放下
        spawnHearts(2)
    }

    // MARK: - 饮水机、猫碗

    /// 有猫正在用、或者正走过去用
    func stationBusy(_ s: Station) -> Bool {
        room.cats.contains { $0.pendingStation === s || $0.usingStation === s }
    }

    private func goToStation(_ s: Station, errand e: Errand, pose: DogPose, _ now: CFTimeInterval) {
        guard !stationBusy(s) else {
            set(.sit, now, 3)
            return
        }
        // 嘴伸到它左边一点点（它们都在地面右头，狗从左边过去）
        let x = s.frame.minX + 1.5 * ps - mouthReach(pose)
        errand = e
        targetX = x
        set(.walk, now, 30)
        facingLeft = x < pos.x
    }

    // MARK: - 回家待着

    /// 狗垫正中间（没有狗垫、或者别的狗已经睡在上面 / 正走过去 = nil）
    func bedSpot() -> CGFloat? {
        guard let h = room.home(.dogBed), h.placed else { return nil }
        let bed = h.settledBedX
        let others = room.dogs.filter { $0 !== self && !$0.isOut && $0.homeHouse == nil }
            .compactMap { d in d.act == .sleep ? Double(d.pos.x) : d.targetX.map(Double.init) }
        return PetHomeRules.bedTaken(bedX: Double(bed), sleepersX: others, tolerance: Double(h.halfWidth)) ? nil : bed
    }

    /// 走过去趴下睡
    func restAt(_ x: CGFloat, _ now: CFTimeInterval) {
        let (lo, hi) = walkRange(lastFloor)
        let tx = min(max(x, lo), hi)
        if abs(tx - pos.x) < 4 {
            mood = min(1, mood + PetHomeRules.comfort(level: room.home(.dogBed)?.level ?? 1))
            set(.sleep, now, .random(in: 60...150))
        } else {
            walkToSocial(x: tx, then: .sleep, faceLeft: Bool.random(), duration: .random(in: 60...150), now: now)
            actUntil = now + 90
        }
    }

    /// 整理模式：醒着待在自己的位置（见 NeatBeds.swift），偶尔走一小段，困了才睡
    func neatDecide(_ now: CFTimeInterval) {
        guard let bed = room.neatBed(of: id) else { neatIdle(now); return }
        let (lo, hi) = walkRange(lastFloor)
        let x = room.neatX(bed, home: .dogBed).map { min(max($0, lo), hi) }
        let next = NeatRules.next(atPlace: x.map { abs($0 - pos.x) < 6 } ?? false, sleepy: needs.isTired, roll: .random(in: 0..<1))
        switch (next, bed) {
        case (.idle, _):
            neatIdle(now)
        case (.stroll, _):
            let far = pos.x + (Bool.random() ? 1 : -1) * .random(in: 90...220)
            walkToSocial(x: min(max(far, lo), hi), then: .sit, faceLeft: Bool.random(), duration: .random(in: 4...9), now: now)
            actUntil = now + 30
        case (_, .upstairs), (_, .downstairs):
            if !room.playhouse.moveIn(self, bed, room: room, now) { set(.sit, now, 1.5) }
        case (_, .dogHouse) where needs.isTired && usableHouse() != nil:
            if let h = usableHouse() { goToHouse(h, now) }
        default:
            guard let x else { neatIdle(now); return }
            if needs.isTired { restAt(x, now); return }
            walkToSocial(x: x, then: Bool.random() ? .sit : .lie, faceLeft: Bool.random(), duration: .random(in: 6...14), now: now)
            actUntil = now + 90
        }
    }

    /// 在自己的位置上：困了就睡，不困就坐着、趴着、摇尾巴、做点小动作
    func neatIdle(_ now: CFTimeInterval) {
        if needs.isTired {
            set(.sleep, now, .random(in: 60...150))
            return
        }
        let a = pickWeighted([(20, .sit), (20, .lie), (16, .wagSit), (8, .headTilt), (5, .yawn), (5, .stretch), (5, .scratch), (3, .bellyUp)])
        let long = a == .sit || a == .lie || a == .wagSit
        set(a, now, long ? .random(in: 8...20) : Self.defaultDuration(a))
    }

    /// 开关整理模式时：手上没有要紧事的话，马上重新想想要干嘛
    func settle(_ now: CFTimeInterval) {
        guard !isPressing, !isOut, !touring else { return }
        switch act {
        case .dragged, .falling: return
        case .inHouse:
            if !room.neatMode || !needs.isTired { actUntil = min(actUntil, now + .random(in: 1...6)) }
        default:
            interrupt()
            set(.stand, now, .random(in: 0.2...1.2))
        }
    }

    // MARK: - 狗窝

    /// 能去的狗窝：买了、住得下、摆在地面上（位置不对就先不去）
    func usableHouse() -> DogHouse? {
        guard let h = room.openDogHouse, h.hasRoom else { return nil }
        let x = h.doorX
        guard x > lastFloor.minX - 80, x < lastFloor.maxX + 80 else { return nil }
        return h
    }

    func goToHouse(_ h: DogHouse, _ now: CFTimeInterval) {
        errand = .house(h)
        targetX = h.doorX
        set(.walk, now, 30)
        facingLeft = h.doorX < pos.x
    }

    /// 钻进狗窝：自己的窗口藏起来（由狗窝画它），帧率降到 2，睡一会儿
    private func enterHouse(_ h: DogHouse, _ now: CFTimeInterval) {
        guard room.openDogHouse === h, h.hasRoom else {
            set(.sleep, now, Self.defaultDuration(.sleep))
            return
        }
        h.enter(self)
        guard h.occupants.contains(where: { $0 === self }) else {
            set(.sleep, now, Self.defaultDuration(.sleep))
            return
        }
        set(.inHouse, now, debugCycleActs ? DogDebug.seconds(.inHouse) : Self.defaultDuration(.inHouse))
        homeHouse = h
        particles.removeAll()
        Log.debug("\(name) 钻进狗窝睡觉")
    }

    /// 在狗窝里：慢慢回精力，睡够了（或者狗窝没了）就出来
    func stepHouse(_ now: CFTimeInterval) {
        guard let h = homeHouse, room.openDogHouse === h else {
            leaveHouse(now)
            return
        }
        pos.x = h.doorX
        pos.y = lastFloor.y
        let rested = needs.energy > 0.97 && now - actStart > 30
        if now >= actUntil || rested { leaveHouse(now) }
    }

    /// 从狗窝出来：在门口伸个懒腰，有时打个哈欠、甩甩毛
    func leaveHouse(_ now: CFTimeInterval) {
        set(.stretch, now, 2.4)                         // set 会顺手调用 leaveHouseQuietly
        if debugCycleActs { return }
        queue = Bool.random() ? [(.yawn, 1.6)] : [(.shake, 1.1)]
        Log.debug("\(name) 从狗窝出来了")
    }

    /// 只做"出来"这件事本身（不换动作）：告诉狗窝、站到门口
    func leaveHouseQuietly() {
        guard let h = homeHouse else { return }
        homeHouse = nil
        h.leave(self)
        pos.x = h.doorX
        pos.y = lastFloor.y
    }

    // MARK: - 跟猫打招呼

    /// 附近一只在地上、看得见的猫
    func pickCat(within range: CGFloat) -> CatController? {
        let (lo, hi) = walkRange(lastFloor)
        var best: CatController?
        var bestDX: CGFloat = range
        for cat in room.cats where isGreetable(cat) {
            let x: CGFloat = cat.pos.x
            guard x > lo - 80, x < hi + 80 else { continue }        // 猫跑到柜子另一边去了：够不着
            let dx: CGFloat = abs(x - pos.x)
            if dx < bestDX {
                best = cat
                bestDX = dx
            }
        }
        return best
    }

    /// 这只猫能不能过去打招呼（看得见、在地上、没被拎着、没躲在猫窝里）
    func isGreetable(_ cat: CatController) -> Bool {
        guard cat.isShowing, !cat.inCondo, cat.surface == .ground else { return false }
        return cat.activity != .dragged
    }

    private func goGreet(_ cat: CatController, _ now: CFTimeInterval) {
        errand = .greet(cat)
        let x = cat.pos.x + (cat.pos.x > pos.x ? -32 : 32)
        targetX = x
        set(.greet, now, 30)
        facingLeft = x < pos.x
    }

    /// 走到猫旁边了：闻一闻，然后鞠躬邀请玩或者摇尾巴；闲着的猫会歪头看它
    private func greetArrived(_ cat: CatController, _ now: CFTimeInterval) {
        facingLeft = cat.pos.x < pos.x
        set(.sniff, now, 2.0)
        let playful = traits.contains(.energetic) || traits.contains(.goofy) || needs.isHyper
        queue = [(playful ? .playBow : .wagSit, 2.4)]
        spawnHearts(1)
        adjustAffinity(with: cat.id, by: 0.03)
        cat.affinities[id.uuidString] = clamp((cat.affinities[id.uuidString] ?? 0) + 0.02, -1.0, 1.0)
        if cat.isIdle {
            cat.facingLeft = pos.x < cat.pos.x
            cat.startAct(.headTilt, now)
        }
    }

    // MARK: - 差事

    /// 目标会动（玩具在滚、猫在走）：每帧更新要去的地方；太久没到、目标没了就算了
    func refreshErrandTarget(_ now: CFTimeInterval) {
        switch errand {
        case .toy(let toy):
            guard toyUsable(toy), now - actStart < 15 else { giveUpErrand(now); return }
            targetX = toyApproachX(toy)
        case .greet(let cat):
            let dx: CGFloat = abs(cat.pos.x - pos.x)
            guard isGreetable(cat), dx < 700, now - actStart < 15 else { giveUpErrand(now); return }
            targetX = cat.pos.x + (cat.pos.x > pos.x ? -32 : 32)
        case .house(let h):
            guard room.openDogHouse === h, h.hasRoom, now - actStart < 40 else { giveUpErrand(now); return }
            targetX = h.doorX
        case .drink, .bowl:
            if now - actStart > 40 { giveUpErrand(now) }
        case .none:
            break
        }
    }

    private func giveUpErrand(_ now: CFTimeInterval) {
        errand = .none
        targetX = nil
        wantsCarry = false
        set(.headTilt, now, 1.6)
    }

    /// 跑差事到了地方
    func arriveErrand(_ now: CFTimeInterval) {
        let e = errand
        errand = .none
        switch e {
        case .toy(let toy):
            guard toyUsable(toy), abs(toy.pos.x - pos.x) < 90 else {
                wantsCarry = false
                set(.headTilt, now, 1.8)
                return
            }
            facingLeft = toy.pos.x < pos.x
            if wantsCarry {
                wantsCarry = false
                startCarry(toy, now)
            } else {
                set(.nudge, now, Self.defaultDuration(.nudge))
                nudgeToy = toy
                nudged = false
            }
        case .drink:
            facingLeft = false
            set(.drink, now, debugCycleActs ? DogDebug.seconds(.drink) : Self.defaultDuration(.drink))
            if Double.random(in: 0..<1) < 0.3 { queue = [(.shake, 1.1)] }
        case .bowl:
            facingLeft = false
            set(.sniffBowl, now, 2.6)
            if Double.random(in: 0..<1) < 0.25 { queue = [(.sneeze, 1.1)] }
        case .house(let h):
            enterHouse(h, now)
        case .greet(let cat):
            greetArrived(cat, now)
        case .none:
            break
        }
    }

    // MARK: - 注意周围

    /// 闲着的时候才会被周围的事吸引（lazy = 趴着也算）
    func canBeInterrupted(lazy: Bool) -> Bool {
        switch act {
        case .stand, .sit, .sniff, .headTilt, .wagSit, .stretch: return true
        case .lie: return lazy
        case .walk: return isIdleWalk
        default: return false
        }
    }

    /// 每 0.25 秒看一眼周围：有人拿着零食、猫疯跑经过、鼠标在旁边晃
    func watchSurroundings(_ now: CFTimeInterval, floor: Floor) {
        guard now >= nextWatchAt else { return }
        nextWatchAt = now + 0.25
        let m = NSEvent.mouseLocation
        let moved = hypot(m.x - lastMouse.x, m.y - lastMouse.y) > 20
        lastMouse = m
        guard !debugCycleActs, !isPressing, !wantsWalk, room.loop?.calmMode != true, !room.neatMode else { return }

        // 1. 有人拿着零食在附近：坐起来讨
        if now >= nextBegAt, canBeInterrupted(lazy: true),
           let stick = room.treats.sticks.first(where: { $0.state == .held && abs($0.pos.x - pos.x) < 240 }) {
            nextBegAt = now + 6
            interrupt()
            facingLeft = stick.pos.x < pos.x
            set(.beg, now, 3.5)
            spawnHearts(1)
            return
        }

        // 2. 猫疯跑经过：活泼的追上去，小卫士叫一声，别的歪头看
        if now >= nextReactAt, canBeInterrupted(lazy: true), let cat = zoomingCat() {
            nextReactAt = now + 25
            reactToZoomingCat(cat, now)
            return
        }

        // 3. 鼠标在旁边晃：跟着走几步
        let mdx: CGFloat = abs(m.x - pos.x)
        let near = mdx < 180 && m.y > floor.y - 20 && m.y < floor.y + 160
        if moved, near, now >= nextFollowAt, canBeInterrupted(lazy: false) {
            nextFollowAt = now + .random(in: 18...35)
            let chance = traits.contains(.loyal) ? 0.6 : 0.35
            if Double.random(in: 0..<1) < chance {
                interrupt()
                begin(.follow, now)
            }
        }
    }

    /// 附近正在疯跑的猫
    private func zoomingCat() -> CatController? {
        for cat in room.cats where cat.zoomiesLeft > 0 {
            guard case .walking = cat.activity, cat.isShowing, cat.surface == .ground else { continue }
            let dx: CGFloat = abs(cat.pos.x - pos.x)
            if dx < 150 { return cat }
        }
        return nil
    }

    private func reactToZoomingCat(_ cat: CatController, _ now: CFTimeInterval) {
        interrupt()
        let (lo, hi) = walkRange(lastFloor)
        let dir: CGFloat = cat.facingLeft ? -1 : 1
        let lively = traits.contains(.energetic) || traits.contains(.goofy) || needs.isHyper
        if lively && needs.energy > 0.3 {
            walk(to: min(max(cat.pos.x + dir * 120, lo), hi), then: .playBow, now, run: true)
            queue = [(.pant, 2.5)]
        } else if traits.contains(.protective) {
            facingLeft = cat.pos.x < pos.x
            set(.bark, now, 1.2)
            emitNote()
        } else {
            facingLeft = cat.pos.x < pos.x
            set(Bool.random() ? .headTilt : .hop, now, Bool.random() ? 2.2 : 0.9)
        }
        Log.debug("\(name) 看到\(cat.name)在疯跑")
    }
}
