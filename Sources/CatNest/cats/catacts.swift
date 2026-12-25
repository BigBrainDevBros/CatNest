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

/// 小动作：不走也不跳，就在原地做的那些事。
enum Act: Equatable {
    case stretch        // 伸懒腰
    case yawn           // 打哈欠
    case earScratch     // 后腿挠耳朵
    case spin           // 追着自己的尾巴转圈
    case knead          // 踩奶：两只前爪一下一下地踩
    case hop            // 开心得原地蹦
    case wiggle         // 撅屁股扭两下，然后往前一扑
    case beg            // 站起来作揖（看到猫条）
    case purr           // 趴着打呼噜，冒音符
    case zoom           // 不是动作本身：排在队伍最后，表示"接着去疯跑"
    // 猫爬架上的动作（见 CatTreeBehavior.swift）
    case scratchPost    // 扒着剑麻柱磨爪子
    case batBall        // 站起来拍毛球
    case lookout        // 在高处左右张望
    case swatDown       // 趴在平台边，往下伸爪子逗下面的猫
    case peek           // 在窗口/柜子边缘探头张望
    case pawBat         // 挥爪逗玩（靠近鼠标或地上玩耍）
    case slowBlink      // 亲密慢眨眼（表达喜爱）
    case sunbathe       // 晒太阳打盹
    case headTilt       // 歪头好奇张望
    case snuggle        // 依偎团成一团
    case happyBounce    // 开心小跳
    case nap            // 不是动作本身：表示"接着睡觉"（软垫床上先踩奶再睡）

    var displayName: String {
        switch self {
        case .stretch: return L10n.tr("Stretch", "伸懒腰", "伸懶腰")
        case .yawn: return L10n.tr("Yawn", "打哈欠", "打哈欠")
        case .earScratch: return L10n.tr("Ear Scratch", "挠耳朵", "撓耳朵")
        case .spin: return L10n.tr("Tail Spin", "追尾巴转圈", "追尾巴轉圈")
        case .knead: return L10n.tr("Knead", "踩奶", "踩奶")
        case .hop: return L10n.tr("Hop", "原地蹦", "原地蹦")
        case .wiggle: return L10n.tr("Wiggle Pounce", "撅屁股准备扑", "撅屁股準備撲")
        case .beg: return L10n.tr("Beg", "站起来作揖", "站起來作揖")
        case .purr: return L10n.tr("Purr", "打呼噜", "打呼嚕")
        case .zoom: return L10n.tr("Zoomies", "疯跑", "瘋跑")
        case .scratchPost: return L10n.tr("Scratch Post", "在剑麻柱上磨爪子", "在劍麻柱上磨爪子")
        case .batBall: return L10n.tr("Bat Ball", "拍毛球", "拍毛球")
        case .lookout: return L10n.tr("Lookout", "站在高处张望", "站在高處張望")
        case .swatDown: return L10n.tr("Swat Down", "往下伸爪子", "往下伸爪子")
        case .peek: return L10n.tr("Window Peek", "探头张望", "探頭張望")
        case .pawBat: return L10n.tr("Paw Bat", "挥爪逗玩", "揮爪逗玩")
        case .slowBlink: return L10n.tr("Slow Blink", "慢眨眼", "慢眨眼")
        case .sunbathe: return L10n.tr("Sunbathe", "晒太阳", "曬太陽")
        case .headTilt: return L10n.tr("Head Tilt", "歪头好奇", "歪頭好奇")
        case .snuggle: return L10n.tr("Snuggle", "依偎打盹", "依偎打盹")
        case .happyBounce: return L10n.tr("Happy Bounce", "开心小跳", "開心小跳")
        case .nap: return L10n.tr("Nap", "睡觉", "睡覺")
        }
    }

    /// 做一次要多久（秒）
    var duration: Double {
        switch self {
        case .stretch: return 2.6
        case .yawn: return 2.0
        case .earScratch: return 2.4
        case .spin: return 2.2
        case .knead: return 3.6
        case .hop: return 1.0
        case .wiggle: return 1.1
        case .beg: return 2.0
        case .purr: return 4.5
        case .zoom: return 0
        case .scratchPost: return 3.4
        case .batBall: return 3.0
        case .lookout: return 5.0
        case .swatDown: return 2.2
        case .peek: return 3.2
        case .pawBat: return 1.6
        case .slowBlink: return 2.4
        case .sunbathe: return 6.0
        case .headTilt: return 2.4
        case .snuggle: return 5.5
        case .happyBounce: return 1.8
        case .nap: return 0
        }
    }
}

extension CatController {

    // MARK: - 小动作

    func startAct(_ act: Act, _ now: CFTimeInterval) {
        if act == .zoom {
            if case .ground = surface { startZoomies(now) } else { chooseNextActivity(now) }
            return
        }
        if act == .nap {
            setActivity(.sleeping, now, duration: .random(in: 40...100))
            return
        }
        Log.debug("\(name) \(act.displayName)")
        setActivity(.acting(act), now, duration: act.duration)
        if act == .hop || act == .purr || act == .knead || act == .happyBounce || act == .snuggle {
            happyUntil = max(happyUntil, activityEnd)
        }
    }

    /// 没事做的时候可以挑的小动作，带权重。onGround = 在地上（有些动作在窗口顶上不合适）
    func idleActs(onGround: Bool) -> [(Double, Act)] {
        let lively: Double = traits.contains(.lively) ? 2 : 1
        var list: [(Double, Act)] = [(5, .stretch), ((needs.isSleepy ? 12 : 5) * (traits.contains(.sleepy) ? 2 : 1), .yawn), (6, .earScratch)]
        if traits.contains(.curious) || emotion == .curious { list.append((5, .headTilt)) }
        if needs.mood > 0.55 { list.append((4, .knead)) }
        if needs.mood > 0.7 { list.append((3, .purr)) }
        if needs.level >= 3 { list.append((3.5, .slowBlink)) }
        if needs.isSleepy || emotion == .affectionate { list.append((4, .snuggle)) }
        let hour = Calendar.current.component(.hour, from: Date())
        if onGround && (9...16).contains(hour) && (quirk == .sunSeeker || traits.contains(.zen) || Bool.random()) {
            list.append((quirk == .sunSeeker ? 7 : 3, .sunbathe))
        }
        if onGround {
            if !needs.isSleepy { list += [(4 * lively, .spin), (5 * lively, .wiggle)] }
            if needs.mood > 0.65 && !needs.isSleepy { list += [(3 * lively, .hop), (3.5 * lively, .happyBounce)] }
            if (traits.contains(.playful) || traits.contains(.lively)) && !needs.isSleepy {
                list.append((3 * lively, .pawBat))
            }
        } else {
            list.append((4, .peek))
        }
        return list
    }

    /// 撅完屁股：往前扑一小段
    func pounceForward(_ now: CFTimeInterval) {
        let t = currentTerrain
        let range = t.walkRange(halfWidth: halfWidth)
        var tx = pos.x + (facingLeft ? -1 : 1) * .random(in: 50...90)
        if !range.contains(tx) { tx = pos.x - (facingLeft ? -1 : 1) * 60 }
        tx = clamp(tx, range.lowerBound, range.upperBound)
        launch(JumpPlan(target: CGPoint(x: tx, y: t.groundY), windowID: nil, apexExtra: 16), now)
    }

    /// 每帧：做动作时冒的小东西
    func actTick(_ now: CFTimeInterval) {
        guard now >= nextActFxAt, let box = currentBox else { return }
        switch activity {
        case .treating:
            nextActFxAt = now + 0.45
            spawnHearts(1)
        case .acting(.purr):
            nextActFxAt = now + 0.9
            particles.append(Particle(kind: .note, x: CGFloat(box.maxX) - 3, y: CGFloat(box.maxY) - 1,
                                      vx: .random(in: -1...1), vy: 4, age: 0, life: 1.5))
        case .acting(.scratchPost):
            nextActFxAt = now + 0.35
            room?.tree.scratchFluff(side: facingLeft ? 1 : -1)
        case .acting(.batBall):
            nextActFxAt = now + .random(in: 0.5...0.8)
            if let tree = room?.tree {
                facingLeft = tree.ballPoint.x < pos.x
                tree.swatBall(facingLeft ? -1 : 1)
            }
        case .acting(.lookout):
            nextActFxAt = now + .random(in: 0.9...1.5)
            facingLeft.toggle()
            if Bool.random() {
                particles.append(Particle(kind: .sparkle, x: CGFloat(box.minX) + .random(in: 0...CGFloat(box.width)),
                                          y: CGFloat(box.maxY), vx: 0, vy: 4, age: 0, life: 0.9))
            }
        case .acting(.hop):
            nextActFxAt = now + 0.3
            particles.append(Particle(kind: .sparkle, x: CGFloat(box.minX) + .random(in: 0...CGFloat(box.width)),
                                      y: CGFloat(box.maxY) - 2, vx: 0, vy: 5, age: 0, life: 0.8))
        case .acting(.peek):
            nextActFxAt = now + 1.0
            facingLeft.toggle()
        case .acting(.pawBat):
            nextActFxAt = now + 0.45
            particles.append(Particle(kind: .sparkle, x: facingLeft ? CGFloat(box.minX) - 2 : CGFloat(box.maxX) + 1,
                                      y: CGFloat(box.minY) + 4, vx: facingLeft ? -2 : 2, vy: 3, age: 0, life: 0.6))
        case .acting(.happyBounce):
            nextActFxAt = now + 0.45
            particles.append(Particle(kind: .heart, x: CGFloat(box.minX) + CGFloat(box.width) * 0.5,
                                      y: CGFloat(box.maxY), vx: .random(in: -1...1), vy: 5, age: 0, life: 0.9))
        case .acting(.snuggle):
            nextActFxAt = now + 1.4
            particles.append(Particle(kind: .note, x: CGFloat(box.maxX) - 2, y: CGFloat(box.maxY) - 1,
                                      vx: .random(in: -1...1), vy: 3.5, age: 0, life: 1.4))
        default:
            break
        }
    }

    /// 做动作时用哪张图
    func actSpriteKey(_ key: inout SpriteKey, _ act: Act, _ now: CFTimeInterval) {
        let t = now - activityStart
        let p = t / max(0.05, activityEnd - activityStart)      // 进度 0...1
        switch act {
        case .stretch:
            key.pose = .stretch; key.frame = (p > 0.2 && p < 0.85) ? 1 : 0; key.eyesClosed = true
        case .yawn:
            key.pose = .yawn; key.frame = (p > 0.25 && p < 0.8) ? 1 : 0; key.eyesClosed = true
        case .earScratch:
            key.pose = .earScratch; key.frame = Int(t * 10) % 2; key.eyesClosed = true
        case .spin:
            key.pose = .walk; key.frame = Int(t * 14) % 4
            if Int(t * 5) % 2 == 1 { key.facingLeft.toggle() }
        case .knead:
            if Int(t * 3) % 2 == 0 { key.pose = .swat; key.frame = 0 } else { key.pose = .stand; key.frame = 0 }
            key.eyesClosed = true
        case .hop:
            key.pose = actOffset(now).y > 2 ? .leap : .stand; key.frame = 0; key.eyesClosed = true
        case .wiggle:
            key.pose = .crouch; key.frame = 0
        case .beg:
            key.pose = .beg; key.frame = Int(t * 4) % 2
        case .purr:
            key.pose = .loaf; key.frame = Int(now / 0.9) % 2; key.eyesClosed = true
        case .zoom, .nap:
            break
        case .scratchPost:
            key.pose = .scratch; key.frame = Int(t * 7) % 2; key.eyesClosed = true
        case .batBall:
            key.pose = .beg; key.frame = Int(t * 6) % 2; key.eyesClosed = false
        case .lookout:
            key.pose = .sit; key.frame = 0; key.eyesClosed = false
        case .swatDown:
            key.pose = .swat; key.frame = Int(t * 5) % 2; key.eyesClosed = false
        case .peek:
            key.pose = .sit; key.frame = Int(t * 1.5) % 2; key.eyesClosed = false
        case .pawBat:
            key.pose = .swat; key.frame = Int(t * 6) % 2; key.eyesClosed = false
        case .slowBlink:
            key.pose = .sit; key.frame = 0; key.eyesClosed = (p > 0.2 && p < 0.75)
        case .sunbathe:
            key.pose = .roll; key.frame = Int(t * 1.2) % 2; key.eyesClosed = true
        case .headTilt:
            key.pose = .headTilt; key.frame = Int(t * 1.8) % 2; key.eyesClosed = false
        case .snuggle:
            key.pose = .snuggle; key.frame = Int(t * 1.1) % 2; key.eyesClosed = true
        case .happyBounce:
            key.pose = .happyBounce; key.frame = Int(t * 5) % 2; key.eyesClosed = true
        }
    }

    /// 做动作时整只猫挪几格（原地蹦往上、扭屁股左右）
    func actOffset(_ now: CFTimeInterval) -> (x: CGFloat, y: CGFloat) {
        guard case .acting(let act) = activity else { return (0, 0) }
        let t = now - activityStart
        let p = min(1, t / max(0.05, activityEnd - activityStart))
        switch act {
        case .hop: return (0, (abs(sin(p * 2 * .pi)) * 5).rounded())      // 连蹦两下
        case .happyBounce: return (0, (abs(sin(p * 3 * .pi)) * 3.5).rounded())
        case .wiggle: return (Int(t * 12) % 2 == 0 ? -1 : 1, 0)
        default: return (0, 0)
        }
    }

    // MARK: - 性格和跟你的电脑互动

    /// 现在是不是闲着（可以被叫去做点别的）
    var isIdle: Bool {
        guard isShowing, !touring, pendingTreat == nil, pendingStation == nil, actQueue.isEmpty else { return false }
        switch activity {
        case .sitting, .licking, .loafing: return !inCondo
        default: return false
        }
    }

    /// 胆小的猫被放下之后：地上有纸箱就钻进去，没有就跑到离鼠标远的那一头
    func hideAfterScare(_ now: CFTimeInterval) {
        Log.debug("\(name) 胆小，躲起来")
        onEvent?(.hid)
        think(.drop, for: 2.5, now, every: 0.5)
        if let box = room?.floorToys.first(where: { $0.kind == .box && $0.availableForCat && $0.claimedBy == nil }) {
            startPlay(with: box, now)
            return
        }
        let range = currentTerrain.walkRange(halfWidth: halfWidth)
        let away: CGFloat = NSEvent.mouseLocation.x > pos.x ? -1 : 1
        zoomiesLeft = 1
        walk(to: clamp(pos.x + away * 380, range.lowerBound, range.upperBound), now)
    }

    /// 你在飞快地打字：它在旁边跟着"踩键盘"
    func typeAlong(_ now: CFTimeInterval) {
        Log.debug("\(name) 陪你打字")
        if let x = cursorTargetX() { facingLeft = x < pos.x }
        onEvent?(.typedAlong)
        actQueue = [.purr]
        startAct(.knead, now)
        requestFrame()
    }

    /// 你发呆好一会儿了：走到鼠标旁边趴下陪着
    func keepCompany(_ now: CFTimeInterval) {
        guard case .ground = surface, cursorTargetX() != nil else { return }
        onEvent?(.keptCompany)
        actQueue = [.purr]
        visitCursor(now)
        requestFrame()
    }

    /// 整点了：伸个懒腰、打个哈欠（也提醒你起来动一动）
    func hourlyStretch(_ now: CFTimeInterval) {
        actQueue = [.yawn]
        startAct(.stretch, now)
        requestFrame()
    }

    // MARK: - 猫条

    /// 现在能不能直接喂（猫条被扔到它身上）
    var canTakeTreat: Bool {
        switch activity {
        case .dragged, .airborne, .crouching, .treating: return false
        default: return true
        }
    }

    /// 现在有没有空跑去吃地上的猫条
    var canFetchTreat: Bool {
        guard isShowing, pendingTreat == nil, case .ground = surface else { return false }
        switch activity {
        case .sitting, .licking, .loafing, .sleeping, .walking, .acting, .rolling: return true
        default: return false
        }
    }

    /// 放下手头所有的打算
    func dropPlans() {
        zoomiesLeft = 0
        pendingVisit = false
        pendingAttraction = nil
        pendingFriend = nil
        pendingClimb = false
        pendingLaunch = nil
        pendingJumpWindow = nil
        pendingStation?.user = nil
        pendingStation = nil
        actQueue.removeAll()
        thoughtUntil = 0
        treeGoal = nil
        pendingTreeWalk = false
        pendingScratch = false
        wantsCondo = false
    }

    /// 地上有猫条：跑过去
    func fetchTreat(_ stick: TreatStick, _ now: CFTimeInterval) {
        Log.debug("\(name) 发现\(stick.isKibble ? "猫粮" : "猫条")，跑过去")
        dropPlans()
        let side: CGFloat = pos.x < stick.pos.x ? -1 : 1
        walk(to: stick.pos.x + side * halfWidth * 0.7, now)
        pendingTreat = stick              // 要在 walk 之后设置：walk 一开始会把它清掉
        stick.claimedBy = self
        zoomiesLeft = 1                   // 用跑的
    }

    /// 跑到猫条旁边了
    func arriveAtTreat(_ stick: TreatStick, _ now: CFTimeInterval) {
        guard stick.state == .resting, abs(stick.pos.x - pos.x) < halfWidth + 40 else {
            setActivity(.sitting, now, duration: 1)     // 被你拿走了
            return
        }
        facingLeft = stick.pos.x < pos.x
        if stick.isKibble {
            startKibble(stick, now)
            return
        }
        stick.remove()
        startTreat(now)
    }

    // MARK: - 你手喂的猫粮

    /// 现在能不能接你手里的猫粮（放到它身上）
    var canTakeKibble: Bool { kibble == nil && !inCondo && canTakeTreat }

    /// 猫粮放到嘴边（或者跑到地上那撮猫粮跟前了）：低头开吃
    func startKibble(_ k: TreatStick, _ now: CFTimeInterval) {
        Log.debug("\(name) 吃你喂的猫粮")
        dropPlans()
        pendingTreat = nil
        cleanupPlay()
        usingStation?.user = nil
        usingStation = nil
        if k.state != .resting {                    // 直接放到猫身上的：摆到它嘴前面
            let side: CGFloat = facingLeft ? -1 : 1
            k.serve(at: CGPoint(x: pos.x + side * (halfWidth * 0.6 + 3 * ps), y: pos.y), by: self)
        } else {                                    // 地上那撮：脸朝着它
            facingLeft = k.pos.x < pos.x
            k.serve(at: k.pos, by: self)
        }
        setActivity(.eating, now, duration: 3.5)
        kibble = k                                  // 要在 setActivity 之后设置：它会清掉旧的
        spawnHearts(1)
        requestFrame()
    }

    /// 吃完手喂的猫粮：跟吃一顿差不多饱，而且是你亲手喂的，更开心。
    /// 饿着的时候喂才加亲密度（碗是免费加满的，不然一直喂就能刷亲密度了）
    func finishKibble(_ k: TreatStick, _ now: CFTimeInterval) {
        kibble = nil
        k.remove()
        let wasHungry = needs.fullness < 0.85
        needs.fullness = min(1, needs.fullness + 0.5 * k.amount)
        needs.cheer(wasHungry ? 0.12 : 0.04)
        if wasHungry { gainBond(2) }
        spawnHearts(wasHungry ? 4 : 2)
        onAte?()
        onEvent?(.handFed)
        Log.debug("\(name) 吃完你喂的猫粮（饱食 \(Int(needs.fullness * 100))%）")
    }

    /// 开吃
    func startTreat(_ now: CFTimeInterval) {
        Log.debug("\(name) 吃猫条")
        dropPlans()
        pendingTreat = nil
        cleanupPlay()
        happyUntil = now + 6
        nextActFxAt = now
        spawnHearts(3)
        setActivity(.treating, now, duration: 5)
        requestFrame()
    }

    /// 吃完了：饱一些、心情拉满、更亲你，然后开心地闹一阵
    func finishTreat(_ now: CFTimeInterval) {
        needs.fullness = min(1, needs.fullness + 0.35)
        needs.mood = 1
        gainBond(3)
        spawnHearts(8)
        happyUntil = now + 2
        onEvent?(.ateTreat)
        Log.debug("\(name) 吃完猫条，超级满足（饱食 \(Int(needs.fullness * 100))%）")
        if case .ground = surface {
            let middle: [Act] = [.spin, .knead, .wiggle, .beg].shuffled()
            actQueue = [.hop, middle[0], .hop, middle[1], .purr, .zoom]
        } else {
            actQueue = [.knead, .purr]          // 在窗口 / 柜子顶上：不蹦不跑，免得掉下去
        }
        setActivity(.licking, now, duration: 1.5)       // 先舔舔嘴
    }

    /// 每帧：你手里拿着猫条的时候，地上闲着的猫会跟着跑，到了跟前就站起来作揖
    func updateTreatChase(_ now: CFTimeInterval) {
        guard let stick = room?.treats.heldStick, isShowing, pendingTreat == nil, pendingStation == nil,
              case .ground = surface, screenUnder(pos)?.frame.contains(stick.pos) == true else { return }
        switch activity {
        case .sitting, .licking, .loafing, .walking, .acting: break
        default: return
        }
        let range = currentTerrain.walkRange(halfWidth: halfWidth)
        let tx = clamp(stick.pos.x, range.lowerBound, range.upperBound)
        if abs(tx - pos.x) > halfWidth * 0.6 + 8 {
            if case .walking = activity {
                activity = .walking(targetX: tx)        // 已经在走：只改目的地，不打断走路动画
                activityEnd = now + 5
            } else {
                dropPlans()
                walk(to: tx, now)
            }
            zoomiesLeft = 1
        } else {
            facingLeft = stick.pos.x < pos.x
            if activity == .acting(.beg) {
                activityEnd = max(activityEnd, now + 0.4)
            } else {
                zoomiesLeft = 0
                actQueue.removeAll()
                setActivity(.acting(.beg), now, duration: 1.5)
            }
        }
    }
}
