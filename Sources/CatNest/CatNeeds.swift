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

/// 猫的状态：饱食度、精力、心情（都是 0...1），加上只涨不降的亲密度。
///
/// 设计原则：不惩罚主人。没人理它，心情只会回到"普通"；饱食度有下限；
/// App 没开或者猫被隐藏的时候，这些数值都不变。
struct Needs: Codable {
    var fullness = 0.8
    var energy = 0.8
    var mood = 0.6
    var bond = 0.0
    var hydration = 0.8             // 水分

    /// 亲密度升到每一级需要的点数
    static let levelThresholds: [Double] = [10, 30, 70, 130, 220]
    /// 每一级解锁的新行为
    static var unlocks: [String] {
        [
            L10n.tr("Nuzzles you with extra hearts when petted", "摸它时会蹭你、冒更多爱心", "摸牠時會蹭你、冒更多愛心"),
            L10n.tr("Walks over to sit beside your cursor", "会走到鼠标旁边坐着陪你", "會走到滑鼠旁邊坐著陪你"),
            L10n.tr("Runs to greet you when you return", "你离开电脑再回来，它会跑来迎接", "你離開電腦再回來，牠會跑來迎接"),
            L10n.tr("Occasionally brings a toy to your cursor", "偶尔叼一个玩具送到你鼠标旁边", "偶爾叼一個玩具送到你滑鼠旁邊"),
            L10n.tr("Hops onto your active window to nap", "会跳到你正在用的窗口上睡觉", "會跳到你正在用的視窗上睡覺")
        ]
    }

    var level: Int { Self.levelThresholds.filter { bond >= $0 }.count }
    var nextUnlock: String? { level < Self.unlocks.count ? Self.unlocks[level] : nil }

    /// 这一级走了多少（0...1），满级时是 1
    var levelProgress: Double {
        let lv = level
        guard lv < Self.levelThresholds.count else { return 1 }
        let start = lv == 0 ? 0 : Self.levelThresholds[lv - 1]
        return (bond - start) / (Self.levelThresholds[lv] - start)
    }

    var isHungry: Bool { fullness < 0.3 }
    var isThirsty: Bool { hydration < 0.3 }
    var isSleepy: Bool { energy < 0.25 }
    var isHyper: Bool { energy > 0.8 && mood > 0.55 }
    var isGloomy: Bool { mood < 0.35 }           // 只有饿了很久才会到这里

    enum Pace { case sleeping, active, idle }

    /// 每帧调用：随时间慢慢变化
    mutating func tick(dt: Double, pace: Pace) {
        fullness = max(0.1, fullness - dt / (8 * 3600))            // 8 小时从满到空，最低 10%
        hydration = max(0.1, hydration - dt / (6 * 3600))          // 6 小时从满到空，最低 10%
        switch pace {
        case .sleeping: energy = min(1, energy + dt / (8 * 60))    // 睡 8 分钟回满
        case .active: energy = max(0, energy - dt / (12 * 60))     // 连续跑跳 12 分钟耗尽
        case .idle: energy = max(0, energy - dt / (90 * 60))
        }
        // 心情慢慢回落到"普通"(0.45)，不会因为没人理就变差；只有饿着 / 渴着的时候才会更低一点
        let floor = (isHungry || isThirsty) ? 0.3 : 0.45
        if mood > floor { mood = max(floor, mood - dt / (3 * 3600)) }
    }

    mutating func cheer(_ amount: Double) { mood = min(1, mood + amount) }

    /// 加亲密度；升级了返回 true
    mutating func addBond(_ points: Double) -> Bool {
        let before = level
        bond += points
        return level > before
    }
}

extension Needs {
    /// 自己写解码：缺的字段用默认值（以后加新状态，老存档也能读）
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        fullness = try c.decodeIfPresent(Double.self, forKey: .fullness) ?? fullness
        energy = try c.decodeIfPresent(Double.self, forKey: .energy) ?? energy
        mood = try c.decodeIfPresent(Double.self, forKey: .mood) ?? mood
        bond = try c.decodeIfPresent(Double.self, forKey: .bond) ?? bond
        hydration = try c.decodeIfPresent(Double.self, forKey: .hydration) ?? hydration
    }
}

/// 状态和亲密度带来的行为。
extension CatController {

    // MARK: - 数值变化

    func tickNeeds(dt: CGFloat) {
        let pace: Needs.Pace
        switch activity {
        case .sleeping: pace = .sleeping
        case .walking, .playing, .airborne, .crouching: pace = .active
        default: pace = .idle
        }
        needs.tick(dt: Double(dt), pace: pace)
    }

    func gainBond(_ points: Double) {
        if needs.addBond(points) {
            Log.debug("亲密度升到 \(needs.level) 级：\(Needs.unlocks[needs.level - 1])")
            spawnHearts(6)
            onEvent?(.bondUp(needs.level))
        }
    }

    /// 被摸：开心；亲密度每 15 秒最多加一次
    func wasPetted(_ now: CFTimeInterval) {
        needs.cheer(0.06)
        if now - lastPetBondAt > 15 {
            lastPetBondAt = now
            gainBond(1)
            onEvent?(.petted)
        }
        if needs.level >= 1 {                    // 1 级：蹭你，多冒两颗爱心
            spawnHearts(2)
            facingLeft = NSEvent.mouseLocation.x < pos.x
        }
    }

    /// 玩得开心
    func playedHappily(_ kind: ToyKind? = nil) {
        needs.cheer(kind != nil && kind == favToy ? 0.2 : 0.08)      // 玩的是最爱的玩具：加倍开心
        gainBond(2)
        if let kind {
            if kind == favToy { spawnHearts(3) }
            onEvent?(.played(kind))
        }
    }

    // MARK: - 鼠标在哪

    /// 鼠标的横向位置（限制在猫能走到的范围里）；鼠标不在猫这块屏幕上就是 nil
    func cursorTargetX() -> CGFloat? {
        let m = NSEvent.mouseLocation
        guard let screen = screenUnder(pos), screen.frame.contains(m) else { return nil }
        let range = currentTerrain.walkRange(halfWidth: halfWidth)
        return clamp(m.x, range.lowerBound, range.upperBound)
    }

    // MARK: - 头顶冒的小图（想吃鱼、乌云）

    func think(_ kind: Particle.Kind, for seconds: Double, _ now: CFTimeInterval, every: Double = 1.4) {
        thoughtEvery = every
        thoughtKind = kind
        thoughtUntil = now + seconds
        nextThoughtAt = now + 0.3
    }

    func emitThought(_ now: CFTimeInterval) {
        guard now < thoughtUntil, now >= nextThoughtAt, let kind = thoughtKind, let box = currentBox else { return }
        nextThoughtAt = now + thoughtEvery
        let x = facingLeft ? CGFloat(box.minX) - 2 : CGFloat(box.maxX) - 5
        particles.append(Particle(kind: kind, x: x, y: CGFloat(box.maxY), vx: 0, vy: 3, age: 0, life: 1.8))
    }

    // MARK: - 新行为

    /// 饿了 / 渴了，可是碗里没东西：坐下看着你，头上冒小鱼或水滴
    func beg(_ now: CFTimeInterval, for kind: Station.Kind = .food) {
        if let x = cursorTargetX() { facingLeft = x < pos.x }
        Log.debug(kind == .food ? "饿了，碗是空的，讨食" : "渴了，没水了，讨水")
        setActivity(.sitting, now, duration: 5)
        think(kind == .food ? .fish : .drop, for: 5, now)
    }

    // MARK: - 吃饭喝水

    /// 这只猫现在想不想用这个碗 / 饮水机
    func wants(_ s: Station) -> Bool {
        (s.kind == .food ? needs.fullness : needs.hydration) < (s.kind == .food && traits.contains(.glutton) ? 0.8 : 0.6) && !s.isEmpty && s.isFree(for: self)
    }

    /// 走到碗 / 饮水机旁边
    func goUse(_ s: Station, _ now: CFTimeInterval) {
        Log.debug("\(name) 去\(s.kind == .food ? "吃饭" : "喝水")")
        dropPlans()
        let range = currentTerrain.walkRange(halfWidth: halfWidth)
        let offset = halfWidth * 0.6 + s.halfWidth
        let nearSide: CGFloat = pos.x <= s.pos.x ? -1 : 1
        var tx = s.pos.x + nearSide * offset
        if !range.contains(tx) { tx = s.pos.x - nearSide * offset }
        walk(to: tx, now)
        pendingStation = s            // 要在 walk 之后设置：walk 一开始会把它清掉
        s.user = self
    }

    /// 走到了：低头开吃 / 开喝
    func startUsing(_ s: Station, _ now: CFTimeInterval) {
        guard !s.isEmpty, abs(s.pos.x - pos.x) < halfWidth + s.halfWidth + 40 else {
            s.user = nil
            setActivity(.sitting, now, duration: 2)
            return
        }
        facingLeft = s.pos.x < pos.x
        setActivity(.eating, now, duration: 3.5)
        usingStation = s              // 要在 setActivity 之后设置
    }

    /// 吃完 / 喝完：碗里少一份，猫的状态涨上去
    func finishUsing(_ s: Station) {
        s.consume()
        s.user = nil
        usingStation = nil
        if s.kind == .food {
            needs.fullness = min(1, needs.fullness + 0.5)
            needs.cheer(0.08)
            onAte?()
        } else {
            needs.hydration = min(1, needs.hydration + 0.6)
            needs.cheer(0.04)
        }
        thoughtUntil = 0
        Log.debug("\(name) \(s.kind == .food ? "吃完了，碗里" : "喝完了，饮水机")还剩 \(Int((s.level * 100).rounded()))%")
    }

    /// 碗 / 饮水机刚被加满：正闲着又饿 / 渴的猫马上过去
    func noticeRefill(_ s: Station, _ now: CFTimeInterval) {
        guard case .ground = surface, pendingStation == nil, wants(s) else { return }   // 已经在去吃 / 喝的路上就不打断
        switch activity {
        case .sitting, .licking, .loafing, .walking: goUse(s, now)
        default: break
        }
    }

    /// 闷闷不乐：趴着，头上一朵小乌云
    func sulk(_ now: CFTimeInterval) {
        Log.debug("闷闷不乐")
        setActivity(.loafing, now, duration: 8)
        think(.gloom, for: 8, now)
    }

    /// 精力太旺：来回疯跑几趟
    func startZoomies(_ now: CFTimeInterval) {
        Log.debug("精力旺盛，疯跑！")
        onEvent?(.zoomies)
        zoomiesLeft = Int.random(in: 3...5)
        zoomNext(now)
    }

    func zoomNext(_ now: CFTimeInterval) {
        let range = currentTerrain.walkRange(halfWidth: halfWidth)
        let mid = (range.lowerBound + range.upperBound) / 2
        let dir: CGFloat = pos.x < mid ? 1 : -1                   // 往空地多的那边跑
        walk(to: pos.x + dir * .random(in: 250...500), now)
    }

    /// 2 级：走到鼠标旁边坐着
    func visitCursor(_ now: CFTimeInterval) {
        guard let x = cursorTargetX() else {
            setActivity(.sitting, now, duration: 4)
            return
        }
        Log.debug("去鼠标旁边陪你")
        pendingVisit = true
        walk(to: x + (x > pos.x ? -40 : 40), now)
    }

    /// 走到鼠标旁边了：坐下看着你
    func arrivedAtCursor(_ now: CFTimeInterval) {
        facingLeft = NSEvent.mouseLocation.x < pos.x
        spawnHearts(1)
        setActivity(.sitting, now, duration: .random(in: 5...9))
    }

    /// 3 级：你离开电脑一阵子又回来了，跑过来迎接
    func greet() {
        guard needs.level >= 3, isShowing else { return }
        switch activity {
        case .dragged, .airborne, .eating, .treating, .playing, .crouching: return
        default: break
        }
        let now = CACurrentMediaTime()
        Log.debug("你回来了！跑过去迎接")
        onEvent?(.greeted)
        needs.cheer(0.05)
        spawnHearts(3)
        if case .ground = surface, let x = cursorTargetX() {
            dropPlans()
            cleanupPlay()
            walk(to: x + (x > pos.x ? -40 : 40), now)
            zoomiesLeft = 1                       // 跑着过去
            pendingVisit = true
        } else {
            happyUntil = now + 1.5
            if activity == .sleeping { setActivity(.sitting, now, duration: 4) }
        }
        requestFrame()
    }

    /// 4 级：叼一个玩具送到鼠标旁边
    func startGift(_ toy: Toy, _ now: CFTimeInterval) {
        Log.debug("想把\(toy.kind.displayName)送给你")
        startPlay(with: toy, now)
        play?.gift = true
        onEvent?(.gift(toy.kind))
    }

    /// 哪些玩具叼得动
    static func canCarry(_ toy: Toy) -> Bool {
        [.yarn, .bell, .mouse, .fish, .catnip].contains(toy.kind) && !toy.isActive && toy.isOnFloor
    }
}
