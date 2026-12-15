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

/// 玩玩具时的小步骤
enum PlayPhase: Equatable {
    case approach   // 走 / 跑过去
    case swat       // 伸爪子拍一下
    case windup     // 扑之前蹲一下
    case leaping    // 在空中（扑、跳起来够东西）
    case sniff      // 低头闻
    case scratch    // 磨爪子
    case roll       // 打滚（猫薄荷）
    case carry      // 叼着走（小鱼）
    case kick       // 抱着蹬（小鱼）
    case inBox      // 待在纸箱里
    case watch      // 盯着看，等机会跳（逗猫棒、泡泡）
}

/// 一次"玩玩具"的过程。用 class 是为了方便在很多函数里直接修改它。
final class PlaySession {
    let toy: Toy
    var phase: PlayPhase = .approach
    var phaseStart: CFTimeInterval
    var phaseEnd: CFTimeInterval
    var running = false             // 跑着追，而不是慢慢走
    var moving = false              // 这一帧在移动（画走路的样子）
    var count = 0                   // 拍了几下 / 扑了几次
    let maxCount: Int
    let deadline: CFTimeInterval    // 最多玩多久
    var hit = false                 // 这一下拍出去了没有
    var targetX: CGFloat = 0        // 叼着玩具要走去的地方
    var napInBox = false            // 在箱子里睡一觉
    var gift = false                // 这次不是玩，是叼去送给主人
    var nextJumpAt: CFTimeInterval = 0

    init(toy: Toy, now: CFTimeInterval) {
        self.toy = toy
        phaseStart = now
        phaseEnd = now + 10
        maxCount = Int.random(in: 3...6)
        deadline = now + 50
    }
}

/// 猫怎么玩每一种玩具。
extension CatController {

    var maxJumpHeight: CGFloat { stage == .kitten ? 190 : 260 }

    // MARK: - 开始 / 结束

    /// immediate = true：玩具就在猫面前（被你扔到猫身上），跳过"走过去"直接开玩
    func startPlay(with toy: Toy, _ now: CFTimeInterval, immediate: Bool = false) {
        if let s = play, s.toy === toy, !immediate { return }
        cleanupPlay()
        pendingLaunch = nil
        pendingJumpWindow = nil
        pendingClimb = false
        pendingVisit = false
        pendingFriend = nil
        pendingStation?.user = nil
        pendingStation = nil
        zoomiesLeft = 0
        let s = PlaySession(toy: toy, now: now)
        s.running = toy.isLively
        if (toy.kind == .wand && toy.heldByUser) || (toy.kind == .bubbles && toy.isActive) {
            s.phase = .watch
            s.phaseEnd = now + 15
        }
        play = s
        toy.claimedBy = self
        Log.debug("去玩\(toy.kind.displayName)")
        if case .ground = surface {
            setActivity(.playing, now)
            if immediate { startRightAway(s, now) }
        } else {
            crouch(for: planJumpDown(), now)    // 先从窗口 / 柜子上下来，落地后接着玩
        }
    }

    /// 你把玩具扔到猫身上：玩具摆到猫面前，猫马上开始玩
    func receiveToy(_ toy: Toy, _ now: CFTimeInterval) {
        let onGround: Bool
        if case .ground = surface { onGround = true } else { onGround = false }
        guard onGround, activity != .airborne, activity != .dragged, let room else {
            // 猫在窗口 / 柜子上或者在空中：玩具照常掉下去，猫自己过去玩
            toy.vel = .zero
            toy.onGround = false
            startPlay(with: toy, now)
            return
        }
        Log.debug("你把\(toy.kind.displayName)扔给了猫")
        gainBond(1)
        let g = room.ground
        let dir: CGFloat = toy.pos.x >= pos.x ? 1 : -1          // 玩具摆在你松手的那一侧
        let wanted: CGFloat
        switch toy.kind {
        case .box: wanted = pos.x                                 // 纸箱直接把猫罩住
        case .scratcher: wanted = pos.x + dir * 7 * ps
        case .fish, .catnip: wanted = pos.x + dir * halfWidth * 0.75
        default: wanted = pos.x + dir * (halfWidth * 0.55 + toy.halfWidth)
        }
        let x = clamp(wanted, g.minX + toy.halfWidth, g.maxX - toy.halfWidth)
        toy.pos = CGPoint(x: x, y: g.y)
        toy.vel = .zero
        toy.onGround = true
        // 猫站在柜子前面这种地方，玩具摆不到它面前：那就让它自己走过去
        startPlay(with: toy, now, immediate: abs(x - wanted) < 20)
    }

    private func startRightAway(_ s: PlaySession, _ now: CFTimeInterval) {
        let toy = s.toy
        facingLeft = toy.pos.x < pos.x
        switch toy.kind {
        case .box:
            pos.x = toy.pos.x
            enterBox(s, now)
        case .mouse, .laser:                    // 扔过来就自动打开，马上开追
            toy.activate(now)
            s.running = true
            setPhase(.approach, now, 10)
        case .bubbles:
            toy.activate(now)
            s.running = true
            setPhase(.watch, now, 12)
        default:
            arrivedAtToy(s, now)
        }
    }

    /// 收拾一下：嘴里叼着的放下，从箱子里出来
    func cleanupPlay() {
        if let toy = carrying {
            carrying = nil
            toy.dropByCat(at: CGPoint(x: pos.x + (facingLeft ? -1 : 1) * halfWidth * 0.5, y: pos.y + 8))
        }
        if let box = inBox {
            inBox = nil
            box.leaveBox(at: pos)
        }
        if let s = play, s.toy.claimedBy === self { s.toy.claimedBy = nil }
        play = nil
    }

    func finishPlay(_ now: CFTimeInterval, happy: Bool, _ reason: String = "") {
        if let s = play { Log.debug("  不玩\(s.toy.kind.displayName)了 \(reason)") }
        let boxX = inBox?.pos.x
        let kind = play?.toy.kind
        cleanupPlay()
        if happy {
            spawnHearts(2)
            playedHappily(kind)
        }
        if activity == .airborne { return }
        if let bx = boxX {
            // 从箱子里跳出来
            let t = currentTerrain
            let side: CGFloat = Bool.random() ? 1 : -1
            let tx = t.landingX(near: bx + side * (halfWidth + 30), halfWidth: halfWidth)
            launch(JumpPlan(target: CGPoint(x: tx, y: t.groundY), windowID: nil, apexExtra: 26), now)
        } else {
            setActivity(.sitting, now, duration: .random(in: 2...5))
        }
    }

    func setPhase(_ phase: PlayPhase, _ now: CFTimeInterval, _ duration: Double) {
        guard let s = play else { return }
        if phase != s.phase { Log.debug("  \(s.toy.kind.displayName)：\(s.phase) → \(phase)") }
        s.phase = phase
        s.phaseStart = now
        s.phaseEnd = now + (debugFast ? duration * 0.5 : duration)
        s.hit = false
        if activity != .playing { setActivity(.playing, now) }
    }

    /// 在地上朝 x 走一步；走到了返回 true
    @discardableResult
    func moveToward(_ x: CGFloat, speed: CGFloat, dt: CGFloat) -> Bool {
        let range = currentTerrain.walkRange(halfWidth: halfWidth)
        let tx = clamp(x, range.lowerBound, range.upperBound)
        let dx = tx - pos.x
        let stepLength = speed * dt
        if abs(dx) <= max(stepLength, 0.5) {
            pos.x = tx
            return true
        }
        facingLeft = dx < 0
        pos.x += dx > 0 ? stepLength : -stepLength
        return false
    }

    // MARK: - 每帧

    func stepPlay(now: CFTimeInterval, dt: CGFloat) {
        guard let s = play else {
            setActivity(.sitting, now, duration: 2)
            return
        }
        let toy = s.toy
        if !toy.availableForCat {               // 玩具被收进柜子、被你拿走了
            finishPlay(now, happy: false, "（玩具被拿走了）")
            return
        }
        if now > s.deadline {
            finishPlay(now, happy: true, "（玩够了）")
            return
        }
        if s.phase == .inBox {
            stepInBox(s, now)
            return
        }
        guard stayOnSurface(now) else { return }
        let t = now - s.phaseStart
        switch s.phase {
        case .approach:
            stepApproach(s, now, dt)
        case .swat:
            if t >= 0.2 && !s.hit {
                s.hit = true
                swatHit(s, now)
            }
            if now >= s.phaseEnd { afterSwat(s, now) }
        case .windup:
            if now >= s.phaseEnd { pounce(s, now) }
        case .leaping:
            setPhase(.approach, now, 6)
        case .sniff:
            if now >= s.phaseEnd { afterSniff(s, now) }
        case .scratch:
            toy.wiggle(now)
            if now >= s.phaseEnd { finishPlay(now, happy: Bool.random()) }
        case .roll:
            if now >= s.phaseEnd {
                toy.claimedBy = nil
                play = nil                       // 猫薄荷劲儿过了，懒洋洋地趴一会儿
                spawnHearts(2)
                playedHappily(toy.kind)
                setActivity(.loafing, now, duration: .random(in: 6...10))
            }
        case .carry:
            s.moving = !moveToward(s.targetX, speed: stage.walkSpeed * 1.2, dt: dt)
            if !s.moving || now >= s.phaseEnd {
                if s.gift {                      // 送到了：放在你鼠标旁边
                    Log.debug("把\(toy.kind.displayName)送到你旁边了")
                    facingLeft = NSEvent.mouseLocation.x < pos.x
                    finishPlay(now, happy: true)
                } else {
                    setPhase(.kick, now, .random(in: 2.5...4))
                }
            }
        case .kick:
            if now >= s.phaseEnd { finishPlay(now, happy: true) }
        case .watch:
            stepWatch(s, now, dt)
        case .inBox:
            break
        }
    }

    // MARK: - 走过去 / 追

    /// 走到玩具旁边哪个位置（不同玩具站的位置不一样）
    private func approachTarget(_ s: PlaySession) -> CGFloat {
        let toy = s.toy
        if let prey = preyX(s) { return prey }
        let side: CGFloat = pos.x <= toy.pos.x ? -1 : 1        // 从自己这一边过去
        let reach: CGFloat
        switch toy.kind {
        case .box: reach = halfWidth * 0.7 + toy.halfWidth + 10
        case .scratcher: reach = 7 * ps
        case .fish, .catnip: reach = halfWidth * 0.75
        default: reach = halfWidth * 0.55 + toy.halfWidth
        }
        return toy.pos.x + side * reach
    }

    /// 会跑的"猎物"在哪（跑起来的老鼠、激光点）
    private func preyX(_ s: PlaySession) -> CGFloat? {
        let toy = s.toy
        if toy.kind == .laser { return toy.dot?.x }
        if toy.kind == .mouse && toy.isActive { return toy.pos.x }
        return nil
    }

    private func stepApproach(_ s: PlaySession, _ now: CFTimeInterval, _ dt: CGFloat) {
        let speed = s.running ? stage.walkSpeed * 2.8 : stage.walkSpeed * 1.4
        let arrived = moveToward(approachTarget(s), speed: speed, dt: dt)
        s.moving = !arrived
        if let prey = preyX(s), abs(prey - pos.x) < 75, now >= s.nextJumpAt {
            facingLeft = prey < pos.x
            setPhase(.windup, now, 0.18)          // 够近了，扑！
            return
        }
        if arrived {
            arrivedAtToy(s, now)
        } else if now >= s.phaseEnd {
            finishPlay(now, happy: false, "（追不上）")
        }
    }

    private func arrivedAtToy(_ s: PlaySession, _ now: CFTimeInterval) {
        let toy = s.toy
        facingLeft = toy.pos.x < pos.x
        if s.gift {                              // 叼起来，送去鼠标那里
            carrying = toy
            toy.pickUpByCat()
            s.targetX = cursorTargetX() ?? pos.x
            setPhase(.carry, now, 10)
            return
        }
        switch toy.kind {
        case .bell, .box: setPhase(.windup, now, 0.3)
        case .scratcher: setPhase(.scratch, now, .random(in: 3...5))
        case .fish: setPhase(.sniff, now, 0.7)
        case .catnip: setPhase(.sniff, now, 1.2)
        default:
            if preyX(s) != nil { setPhase(.windup, now, 0.18) } else { setPhase(.swat, now, 0.45) }
        }
    }

    // MARK: - 拍

    private func swatHit(_ s: PlaySession, _ now: CFTimeInterval) {
        let toy = s.toy
        let dir: CGFloat = facingLeft ? -1 : 1
        Log.debug("拍\(toy.kind.displayName)！")
        switch toy.kind {
        case .yarn:
            toy.push(vx: dir * .random(in: 150...260), vy: 40)          // 毛线球被拍得滚出去
        case .mouse:
            toy.push(vx: dir * 80, vy: 60)
            if Double.random(in: 0..<1) < 0.4 { toy.activate(now) }    // 碰到发条，老鼠跑起来了
        case .wand:
            toy.wiggle(now)
            toy.push(vx: dir * 30, vy: 0)
        case .laser:
            if Double.random(in: 0..<1) < 0.45 { toy.activate(now) }   // 碰到开关了
        case .bubbles:
            if Double.random(in: 0..<1) < 0.5 { toy.activate(now) }
        default:
            toy.wiggle(now)
        }
    }

    private func afterSwat(_ s: PlaySession, _ now: CFTimeInterval) {
        s.count += 1
        let toy = s.toy
        if toy.isActive {                        // 老鼠跑起来了 / 激光开了 / 泡泡出来了
            s.running = true
            setPhase(toy.kind == .bubbles ? .watch : .approach, now, 12)
            return
        }
        switch toy.kind {
        case .yarn:
            if s.count >= s.maxCount {
                finishPlay(now, happy: true)
            } else {
                s.running = true
                setPhase(.approach, now, 6)      // 追着滚走的毛线球
            }
        case .wand, .mouse:
            if s.count >= 2 { finishPlay(now, happy: false) } else { setPhase(.swat, now, 0.45) }
        default:
            finishPlay(now, happy: false)
        }
    }

    // MARK: - 扑 / 跳

    private func pounce(_ s: PlaySession, _ now: CFTimeInterval) {
        let toy = s.toy
        let t = currentTerrain
        var tx = toy.pos.x
        if let prey = preyX(s) { tx = prey + (toy.kind == .mouse ? toy.vel.dx * 0.3 : 0) }   // 预判老鼠会跑到哪
        tx = t.landingX(near: tx, halfWidth: halfWidth)
        s.phase = .leaping
        s.nextJumpAt = now + 0.5
        Log.debug("扑\(toy.kind.displayName)")
        launch(JumpPlan(target: CGPoint(x: tx, y: t.groundY), windowID: nil, apexExtra: toy.kind == .box ? 24 : 28), now)
    }

    /// 在空中时：碰到泡泡就拍破，碰到羽毛就让它晃
    func playAirTick(_ now: CFTimeInterval) {
        guard let s = play, s.phase == .leaping else { return }
        let paw = CGPoint(x: pos.x + (facingLeft ? -1 : 1) * halfWidth * 0.4, y: pos.y + catHeight * 0.75)
        switch s.toy.kind {
        case .bubbles:
            if s.toy.popBubble(near: paw, radius: 22) {
                s.count += 1
                Log.debug("拍破一个泡泡")
            }
        case .wand:
            if let tip = s.toy.featherTip, hypot(tip.x - paw.x, tip.y - paw.y) < 26, now >= s.toy.wiggleUntil - 0.3 {
                s.toy.wiggle(now)
                s.count += 1
                Log.debug("碰到羽毛了")
            }
        default:
            break
        }
    }

    /// 玩的过程中落地了（由 didLand 调用）
    func playLanded(_ now: CFTimeInterval) {
        guard let s = play else { return }
        guard case .ground = surface else {
            finishPlay(now, happy: false)
            return
        }
        let toy = s.toy
        setActivity(.playing, now)
        let dx = abs(toy.pos.x - pos.x)
        let dir: CGFloat = facingLeft ? -1 : 1
        switch toy.kind {
        case .box:
            if dx < toy.halfWidth && toy.isOnFloor { enterBox(s, now) } else { setPhase(.approach, now, 6) }
        case .bell:
            if dx < 30 {                          // 扑中了：铃铛被弹起来
                toy.push(vx: dir * .random(in: 60...140), vy: .random(in: 230...300))
                toy.addNotes(3)
                s.count += 1
            }
            if s.count >= s.maxCount {
                finishPlay(now, happy: true)
            } else {
                s.running = true
                setPhase(.approach, now, 6)
            }
        case .mouse:
            if toy.isActive && dx < 28 {
                toy.deactivate()
                Log.debug("抓到老鼠了！")
                finishPlay(now, happy: true)
            } else if toy.isActive {
                setPhase(.approach, now, 8)
            } else {
                finishPlay(now, happy: true)
            }
        case .laser:
            if toy.isActive { setPhase(.approach, now, 8) } else { finishPlay(now, happy: false) }
        case .wand, .bubbles:
            setPhase(.watch, now, 10)
        default:
            setPhase(.approach, now, 6)
        }
    }

    // MARK: - 纸箱

    private func enterBox(_ s: PlaySession, _ now: CFTimeInterval) {
        let box = s.toy
        inBox = box
        box.occupied = true
        box.vel = .zero
        pos.x = box.pos.x
        s.napInBox = Double.random(in: 0..<1) < 0.4
        Log.debug(s.napInBox ? "钻进纸箱，打个盹" : "钻进纸箱")
        setPhase(.inBox, now, s.napInBox ? .random(in: 15...30) : .random(in: 6...12))
    }

    private func stepInBox(_ s: PlaySession, _ now: CFTimeInterval) {
        guard keepOnGround(now) else {           // 地面变了（比如进全屏），连箱子一起掉
            cleanupPlay()
            return
        }
        s.toy.pos = pos
        if s.napInBox && now - s.phaseStart > 3 { emitZzz(now) }
        if now >= s.phaseEnd { finishPlay(now, happy: true) }
    }

    // MARK: - 闻（小鱼、猫薄荷）

    private func afterSniff(_ s: PlaySession, _ now: CFTimeInterval) {
        let toy = s.toy
        switch toy.kind {
        case .fish:
            carrying = toy
            toy.pickUpByCat()
            let range = currentTerrain.walkRange(halfWidth: halfWidth)
            var tx = pos.x + (Bool.random() ? 1 : -1) * CGFloat.random(in: 80...220)
            if !range.contains(tx) { tx = 2 * pos.x - tx }
            s.targetX = clamp(tx, range.lowerBound, range.upperBound)
            Log.debug("叼起小鱼")
            setPhase(.carry, now, 6)
        case .catnip:
            toy.emitLeaves(until: now + 5)
            spawnHearts(3)
            Log.debug("闻到猫薄荷，打滚！")
            setPhase(.roll, now, .random(in: 4...6))
        default:
            finishPlay(now, happy: false)
        }
    }

    // MARK: - 盯着看（逗猫棒被拎着、泡泡在飘）

    private func stepWatch(_ s: PlaySession, _ now: CFTimeInterval, _ dt: CGFloat) {
        let toy = s.toy
        let ground = currentTerrain.groundY
        var target: CGPoint?
        if toy.kind == .wand { target = toy.featherTip }
        if toy.kind == .bubbles { target = toy.bestBubble(near: pos.x, ground: ground, maxHeight: maxJumpHeight) }
        guard let tp = target else {
            s.moving = false
            if !toy.isLively && toy.bubbleCenters().isEmpty || now >= s.phaseEnd {
                finishPlay(now, happy: s.count > 0)
            }
            return
        }
        let dx = tp.x - pos.x
        if abs(dx) > 16 {
            s.moving = !moveToward(tp.x, speed: stage.walkSpeed * 2.4, dt: dt)
        } else {
            s.moving = false
        }
        let height = tp.y - ground
        if abs(dx) < 45, height > 14, height < maxJumpHeight, now >= s.nextJumpAt {
            s.nextJumpAt = now + .random(in: 0.5...1.1)
            s.phase = .leaping
            let tx = currentTerrain.landingX(near: tp.x, halfWidth: halfWidth)
            launch(JumpPlan(target: CGPoint(x: tx, y: ground), windowID: nil,
                            apexExtra: max(10, height - catHeight * 0.55)), now)
        }
    }

    // MARK: - 画面

    func playSpriteKey(_ key: inout SpriteKey, _ now: CFTimeInterval) {
        guard let s = play else { return }
        let t = now - s.phaseStart
        key.eyesClosed = false
        switch s.phase {
        case .approach, .carry:
            key.pose = s.moving ? .walk : .stand
            key.frame = Int(now * (s.running ? 14 : 9)) % 4
        case .swat:
            key.pose = .swat
            key.frame = t < 0.2 ? 0 : 1
        case .windup:
            key.pose = .crouch
        case .leaping:
            key.pose = .leap
        case .sniff:
            key.pose = .sniff
            key.frame = Int(t * 4) % 2
        case .scratch:
            key.pose = .scratch
            key.frame = Int(t * 7) % 2
        case .roll, .kick:
            key.pose = .roll
            key.frame = Int(t * (s.phase == .kick ? 9 : 4)) % 2
        case .inBox:
            if s.napInBox && t > 3 {
                key.pose = .sleep
                key.frame = Int(now / 1.4) % 2
            } else {
                key.pose = .sit
                key.frame = Int(now / 0.9) % 2
            }
        case .watch:
            key.pose = s.moving ? .walk : .sit
            key.frame = s.moving ? Int(now * 12) % 4 : 0
        }
    }

    // MARK: - Playroom 通知过来的事

    /// 有玩具"活"起来了（老鼠跑了、激光开了、逗猫棒被拎起来了……）
    func toyWantsAttention(_ toy: Toy, _ now: CFTimeInterval) {
        guard toy.availableForCat, toy.claimedBy == nil || toy.claimedBy === self else { return }
        switch activity {
        case .dragged, .airborne, .eating, .treating, .crouching:
            return
        case .playing:
            if let s = play, s.toy === toy {
                s.running = true
                return
            }
            if Bool.random() { return }            // 正玩别的，有一半机会不理
        case .sleeping:
            if Double.random(in: 0..<1) < 0.35 { return }   // 睡得太香，没醒
        default:
            break
        }
        if case .window = surface, Bool.random() { return }
        startPlay(with: toy, now)
    }

    func toyGrabbedByUser(_ toy: Toy) {
        let now = CACurrentMediaTime()
        if toy.kind == .wand {
            toyWantsAttention(toy, now)
            if let s = play, s.toy === toy, s.phase != .leaping { setPhase(.watch, now, 15) }
            return
        }
        if let s = play, s.toy === toy { finishPlay(now, happy: false) }
    }

    func toyStored(_ toy: Toy) {
        if let s = play, s.toy === toy { finishPlay(CACurrentMediaTime(), happy: false) }
    }

    /// 柜门打开时猫正站在柜子上：吓一跳，跳下来
    func cabinetOpened() {
        guard case .cabinet = surface, activity != .airborne, activity != .dragged else { return }
        Log.debug("柜门开了，吓得跳下来")
        crouch(for: planJumpDown(), CACurrentMediaTime())
        requestFrame()
    }

    /// --debug-play：把指定玩具放到猫旁边，马上去玩
    func debugPlay(_ kind: ToyKind, _ now: CFTimeInterval) {
        guard let toy = room?.toys.first(where: { $0.kind == kind }) else { return }
        toy.inCabinet = false
        toy.needsPlacement = false
        toy.vel = .zero
        let range = currentTerrain.walkRange(halfWidth: halfWidth)
        let x = pos.x + 140 < range.upperBound - 40 ? pos.x + 140 : pos.x - 140
        toy.pos = CGPoint(x: clamp(x, range.lowerBound + 40, range.upperBound - 40), y: pos.y + 40)
        toy.onGround = false
        if kind == .mouse || kind == .laser || kind == .bubbles { toy.activate(now) }
        Log.debug("[调试] 拿出\(kind.displayName)")
        startPlay(with: toy, now)
    }
}
