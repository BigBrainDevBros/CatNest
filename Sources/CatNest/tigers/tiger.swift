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

/// 一只老虎的存档记录（新加的字段都要给默认值，老存档才读得出来）
struct TigerRecord: Codable {
    var id = UUID()
    var name: String
    var adoptedAt = Date()
    var fullness: Double? = nil         // 饱不饱（0...1）
    var mood: Double? = nil             // 心情（0...1）
    var bond: Double? = nil             // 亲密度（0...100）
    var treatsFed: Int? = nil           // 一共喂过几次零食
}

/// 养老虎的规则（纯函数，测试直接用）
enum TigerRules {
    /// 最多养几只（老虎个子大，两只就够热闹了）
    static let maxTigers = 2
    /// 商店里领养第 1、2 只要多少小鱼干（开局选老虎的那只免费，算第 1 只）
    static let prices = [300, 400]

    /// 再领养一只要多少钱；满了就是 nil
    static func price(owned: Int) -> Int? {
        owned >= 0 && owned < min(maxTigers, prices.count) ? prices[owned] : nil
    }

    /// 大约 6 小时从饱到饿
    static let hungerPerSecond = 1.0 / (6 * 3600)

    /// 吃一口零食以后有多饱；太饱了（> 0.9）就不吃了
    static func afterTreat(_ fullness: Double) -> Double? {
        fullness > 0.9 ? nil : min(1, fullness + 0.35)
    }

    /// 挑下一件事时看的情况
    struct Context {
        var calm = false            // 安静模式
        var daytime = true
        var hungry = false
        var toyNearby = false       // 地上有能扑的玩具
    }

    /// 每件事的权重。"大猫咪"性格：爱睡觉、爱趴着、爱扑东西，不凶
    static func weights(_ c: Context) -> [(Double, Tiger.Act)] {
        if c.calm {
            return [(40, .sleep), (30, .loaf), (15, .sit), (10, .groom), (5, .yawn)]
        }
        let night: Double = c.daytime ? 1 : 2
        return [
            (c.hungry ? 14 : 22, .walk), (12, .sit), (16, .loaf), (14 * night, .sleep),
            (10, .groom), (5, .yawn), (6, .stand), (c.toyNearby ? 12 : 0, .crouch),
        ]
    }
}

/// 桌面上的一只小老虎。状态、每帧、窗口、画面、鼠标都在这里（比蛇简单）
@MainActor
final class Tiger: PixelMouseHandler {
    /// 现在在干什么
    enum Act: Hashable, CaseIterable {
        case walk           // 慢悠悠地走
        case stand          // 站着，尾巴尖甩一甩
        case sit            // 坐着
        case loaf           // 趴着
        case sleep          // 趴着睡
        case groom          // 舔爪子
        case yawn           // 张大嘴打哈欠（像一声小小的"嗷"）
        case happy          // 被摸了，眯眼笑
        case crouch         // 压低身子，准备扑
        case leap           // 扑出去（在空中）
        case dragged        // 被你拎着
        case falling        // 被放下来，往下掉
    }

    let id: UUID
    var name: String
    let adoptedAt: Date
    unowned let room: Playroom
    let book: TigerArtBook
    let ps = CatCanvas.pixelSize
    var touring = false                 // 正在游乐屋里玩

    var fullness: Double
    var mood: Double
    var bond: Double
    var treatsFed: Int

    var onClick: (@MainActor (Tiger) -> Void)?
    var onRightClick: (@MainActor (Tiger) -> Void)?

    var pos = CGPoint.zero              // 脚底中间（全局屏幕坐标）
    var vel = CGVector.zero
    var facingLeft = false
    var placed = false
    private(set) var act: Act = .sit
    var actStart: CFTimeInterval = 0
    var actUntil: CFTimeInterval = 0
    var targetX: CGFloat?
    var afterArrive: Act = .sit
    weak var pounceToy: Toy?
    var lastFloor = Floor(y: 0, minX: 0, maxX: 0)
    var recentActs: [Act] = []

    var particles: [Particle] = []
    private var nextZzzAt: CFTimeInterval = 0
    private var rubAmount: CGFloat = 0

    private let panel: PetPanel
    private let view: PixelView
    private let canvasSize: NSSize
    private var canvasOrigin = NSPoint.zero
    private var box: GridBox?
    private var shownSignature = ""
    private var isPressing = false
    private var pressPoint = CGPoint.zero
    private var drag = DragTracker()

    /// 窗口比老虎高 8 格，给爱心、Zzz 留地方
    static let headroom = 8
    /// 走路速度（点 / 秒）
    static let walkSpeed: CGFloat = 46

    init(record r: TigerRecord, room: Playroom) {
        id = r.id
        name = r.name
        adoptedAt = r.adoptedAt
        self.room = room
        book = TigerArtBook(base: room.art.palette)
        fullness = min(max(r.fullness ?? 0.8, 0), 1)
        mood = min(max(r.mood ?? 0.7, 0), 1)
        bond = min(max(r.bond ?? 0, 0), 100)
        treatsFed = r.treatsFed ?? 0
        let size = NSSize(width: CGFloat(TigerArtist.width) * CatCanvas.pixelSize,
                          height: CGFloat(TigerArtist.height + Self.headroom) * CatCanvas.pixelSize)
        canvasSize = size
        panel = PetPanel(size: size, level: PetPanel.Layer.cat)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
    }

    var record: TigerRecord {
        TigerRecord(id: id, name: name, adoptedAt: adoptedAt, fullness: fullness, mood: mood, bond: bond, treatsFed: treatsFed)
    }

    var isHungry: Bool { fullness < 0.3 }
    var isAsleep: Bool { act == .sleep }

    /// 老虎在屏幕上实际占的范围
    var spriteFrame: CGRect {
        let f = CGRect(origin: canvasOrigin, size: canvasSize)
        guard let b = box else { return f }
        return CGRect(x: f.minX + CGFloat(b.minX) * ps, y: f.minY + CGFloat(b.minY) * ps,
                      width: CGFloat(b.width) * ps, height: CGFloat(b.height) * ps)
    }

    var moodText: String {
        if isAsleep { return L10n.tr("Snoozing", "在打呼噜", "在打呼嚕") }
        if isHungry { return L10n.tr("Peckish", "有点饿", "有點餓") }
        if mood > 0.75 { return L10n.tr("Purring", "开心得呼噜呼噜", "開心得呼嚕呼嚕") }
        if mood < 0.35 { return L10n.tr("A bit lonely", "有点寂寞", "有點寂寞") }
        return L10n.tr("Relaxed", "懒洋洋的", "懶洋洋的")
    }

    /// 猫会远远地来看老虎（有点怕它）
    var attractions: [Attraction] {
        guard placed, !room.hidden, !room.isTucked(id), act != .dragged, act != .falling, act != .leap else { return [] }
        return [Attraction(id: "tiger-\(id.uuidString)", x: pos.x, kind: .wary, weight: 4)]
    }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat, floor: Floor) {
        let restful = act == .sleep || act == .loaf
        fullness = max(0, fullness - TigerRules.hungerPerSecond * Double(dt) * (restful ? 0.6 : 1))
        let moodFloor = isHungry ? 0.3 : 0.5
        if mood > moodFloor { mood = max(moodFloor, mood - Double(dt) / 3000) }
        updateParticles(dt: dt)
        lastFloor = floor
        let (lo, hi) = walkRange(floor)
        if !placed {
            pos = CGPoint(x: .random(in: lo...hi), y: floor.y)
            placed = true
            facingLeft = Bool.random()
            set(.sit, now, 2)
        }
        switch act {
        case .dragged:
            return
        case .falling:
            stepFall(now, dt: dt, floor: floor, lo: lo, hi: hi)
            return
        case .leap:
            stepLeap(now, dt: dt, floor: floor, lo: lo, hi: hi)
            return
        default:
            break
        }
        if touring { return }                       // 在游乐屋里玩：位置由游乐屋管（见 Playhouse.swift）
        if pos.y > floor.y + 2 {                    // 脚下的地面变低了（关了游乐场、进了全屏）：掉下去
            vel = .zero
            set(.falling, now, 10)
            return
        }
        pos.y = floor.y
        if pos.x < lo - 1 || pos.x > hi + 1 {       // 跑到地面外面了：远就直接放回来，近就走回来
            let back = min(max(pos.x, lo), hi)
            if abs(back - pos.x) > 260 { pos.x = back } else if act != .walk { walk(to: back, then: .sit, now) }
        }
        switch act {
        case .walk:
            stepWalk(now, dt: dt)
        case .crouch:
            if now >= actUntil { startLeap(now) }
        case .sleep:
            emitZzz(now)
            if now >= actUntil { set(.yawn, now, 1.6) }
        default:
            if now >= actUntil { decide(now) }
        }
    }

    /// 老虎能站的左右范围（身体中间那一点）
    func walkRange(_ floor: Floor) -> (CGFloat, CGFloat) {
        let half = 22 * ps
        var lo = floor.minX + half, hi = floor.maxX - half
        if hi < lo { (lo, hi) = ((lo + hi) / 2, (lo + hi) / 2) }
        return (lo, hi)
    }

    func set(_ a: Act, _ now: CFTimeInterval, _ duration: Double) {
        act = a
        actStart = now
        actUntil = now + duration
    }

    // MARK: - 想做什么

    func decide(_ now: CFTimeInterval) {
        if room.neatMode {
            neatDecide(now)
            return
        }
        let calm = room.loop?.calmMode == true
        // 鼠标就在旁边：转过去坐着看你，偶尔压低身子想扑
        let m = NSEvent.mouseLocation
        if !calm, abs(m.x - pos.x) < 160, m.y > pos.y - 20, m.y < pos.y + 180, Double.random(in: 0..<1) < 0.35 {
            facingLeft = m.x < pos.x
            set(Bool.random() ? .sit : .stand, now, .random(in: 3...6))
            return
        }
        let hour = Calendar.current.component(.hour, from: Date())
        let ctx = TigerRules.Context(calm: calm, daytime: hour >= 8 && hour < 20, hungry: isHungry,
                                     toyNearby: pounceTarget() != nil)
        let options = TigerRules.weights(ctx).map { ($0.1 == .walk || !recentActs.contains($0.1) ? $0.0 : $0.0 * 0.3, $0.1) }
        let chosen = pick(options)
        recentActs.append(chosen)
        if recentActs.count > 3 { recentActs.removeFirst() }
        begin(chosen, now)
    }

    private func pick(_ options: [(Double, Act)]) -> Act {
        let total = options.reduce(0.0) { $0 + max(0, $1.0) }
        var r = Double.random(in: 0..<max(total, 0.0001))
        for (w, a) in options {
            r -= max(0, w)
            if r < 0 { return a }
        }
        return options.last?.1 ?? .sit
    }

    func begin(_ a: Act, _ now: CFTimeInterval) {
        let (lo, hi) = walkRange(lastFloor)
        switch a {
        case .walk:
            var x = CGFloat.random(in: lo...hi)
            if abs(x - pos.x) < 80 { x = min(max(pos.x + (Bool.random() ? 200 : -200), lo), hi) }
            walk(to: x, then: Bool.random() ? .sit : .stand, now)
        case .crouch:
            guard let toy = pounceTarget() else { set(.sit, now, 3); return }
            // 先走到离玩具一扑远的地方，再压低身子
            pounceToy = toy
            let side: CGFloat = pos.x < toy.pos.x ? -1 : 1
            walk(to: min(max(toy.pos.x + side * 70, lo), hi), then: .crouch, now)
        case .sleep:
            // 有老虎窝：走回去睡
            if let x = denSpot(), abs(x - pos.x) > 4 {
                walk(to: x, then: .sleep, now)
            } else {
                mood = min(1, mood + PetHomeRules.comfort(level: room.home(.tigerDen)?.level ?? 1))
                set(.sleep, now, .random(in: 50...140))
            }
        case .loaf: set(.loaf, now, .random(in: 10...25))
        case .sit: set(.sit, now, .random(in: 4...9))
        case .stand: set(.stand, now, .random(in: 3...6))
        case .groom: set(.groom, now, .random(in: 4...7))
        case .yawn: set(.yawn, now, 1.8)
        default: set(a, now, 3)
        }
    }

    /// 老虎窝正中间（没有窝、或者另一只已经睡在里面 / 正走过去 = nil）
    private func denSpot() -> CGFloat? {
        guard let h = room.home(.tigerDen), h.placed else { return nil }
        let others = room.tigers.filter { $0 !== self }
            .compactMap { t in t.act == .sleep ? Double(t.pos.x) : t.targetX.map(Double.init) }
        guard !PetHomeRules.bedTaken(bedX: Double(h.settledBedX), sleepersX: others, tolerance: Double(h.halfWidth)) else { return nil }
        let (lo, hi) = walkRange(lastFloor)
        return min(max(h.settledBedX, lo), hi)
    }

    /// 整理时：醒着待在自己的位置（见 NeatBeds.swift），偶尔走一小段，困了才睡
    private func neatDecide(_ now: CFTimeInterval) {
        guard let bed = room.neatBed(of: id) else { neatIdle(now); return }
        let (lo, hi) = walkRange(lastFloor)
        let x = room.neatX(bed, home: .tigerDen).map { min(max($0, lo), hi) }
        switch NeatRules.next(atPlace: x.map { abs($0 - pos.x) < 4 } ?? false, sleepy: false, roll: .random(in: 0..<1)) {
        case .stroll:
            walk(to: min(max(pos.x + (Bool.random() ? 1 : -1) * .random(in: 100...240), lo), hi), then: .sit, now)
        case .goHome:
            if let x {
                walk(to: x, then: .loaf, now)
            } else if !room.playhouse.moveIn(self, bed, room: room, now) {
                set(.sit, now, 1.5)
            }
        default:
            neatIdle(now)
        }
    }

    /// 在自己的位置上：趴着、坐着、舔爪子、打哈欠，偶尔打个盹
    func neatIdle(_ now: CFTimeInterval) {
        if NeatRules.dozy() {
            set(.sleep, now, .random(in: 40...90))
        } else {
            begin(pick([(30, .loaf), (20, .sit), (18, .groom), (8, .yawn), (8, .stand)]), now)
        }
    }

    /// 开始 / 结束整理时：马上重新想想要干嘛
    func settle(_ now: CFTimeInterval) {
        guard !touring else { return }
        switch act {
        case .dragged, .falling, .leap: return
        default:
            targetX = nil
            pounceToy = nil
            set(.stand, now, .random(in: 0.2...1.2))
        }
    }

    /// 能扑的玩具：在地上、没人在玩、离得不太远
    func pounceTarget() -> Toy? {
        let (lo, hi) = walkRange(lastFloor)
        return room.floorToys.filter { t in
            !t.occupied && t.claimedBy == nil && !t.heldByUser && !t.carriedByCat && t.onGround
                && t.pos.x > lo && t.pos.x < hi && abs(t.pos.x - pos.x) < 500
        }.randomElement()
    }

    // MARK: - 走路

    func walk(to x: CGFloat, then next: Act, _ now: CFTimeInterval) {
        targetX = x
        afterArrive = next
        facingLeft = x < pos.x
        set(.walk, now, Double(abs(x - pos.x) / Self.walkSpeed) * 1.5 + 2)
    }

    private func stepWalk(_ now: CFTimeInterval, dt: CGFloat) {
        guard let tx = targetX else { decide(now); return }
        let stepLen = Self.walkSpeed * dt * (isHungry ? 0.85 : 1)
        let dx = tx - pos.x
        if abs(dx) <= stepLen || now >= actUntil {
            if abs(dx) <= stepLen { pos.x = tx }
            targetX = nil
            arrive(now)
        } else {
            facingLeft = dx < 0
            pos.x += dx > 0 ? stepLen : -stepLen
        }
    }

    private func arrive(_ now: CFTimeInterval) {
        let next = afterArrive
        afterArrive = .sit
        if next == .crouch {
            guard let toy = pounceToy, toy.isOnFloor, !toy.occupied else {
                pounceToy = nil
                set(.sit, now, 3)
                return
            }
            facingLeft = toy.pos.x < pos.x
            set(.crouch, now, 1.4)                  // 压低身子扭两下屁股
            return
        }
        begin(next, now)
    }

    // MARK: - 扑

    private func startLeap(_ now: CFTimeInterval) {
        let dir: CGFloat = facingLeft ? -1 : 1
        let dist = pounceToy.map { abs($0.pos.x - pos.x) } ?? 70
        let airtime: CGFloat = 0.55
        vel = CGVector(dx: dir * dist / airtime, dy: Physics.gravity * airtime / 2)
        set(.leap, now, 3)
    }

    private func stepLeap(_ now: CFTimeInterval, dt: CGFloat, floor: Floor, lo: CGFloat, hi: CGFloat) {
        vel.dy -= Physics.gravity * dt
        pos.x = min(max(pos.x + vel.dx * dt, lo), hi)
        pos.y += vel.dy * dt
        guard pos.y <= floor.y, vel.dy < 0 else { return }
        pos.y = floor.y
        vel = .zero
        // 扑到了：玩具被拍飞一小下，冒爱心
        if let toy = pounceToy, toy.isOnFloor, abs(toy.pos.x - pos.x) < 60 {
            toy.vel = CGVector(dx: (facingLeft ? -1 : 1) * 160, dy: 180)
            toy.onGround = false
            mood = min(1, mood + 0.08)
            spawnHearts(2)
        }
        pounceToy = nil
        set(.sit, now, .random(in: 2...4))
    }

    // MARK: - 被照顾

    /// 摸摸：眯眼笑，冒爱心
    func pet() {
        let now = CACurrentMediaTime()
        guard act != .dragged, act != .falling, act != .leap else { return }
        targetX = nil
        pounceToy = nil
        bond = min(100, bond + 1)
        mood = min(1, mood + 0.08)
        set(.happy, now, 2.2)
        spawnHearts(2)
        room.requestFrame()
    }

    /// 喂零食。吃饱了就返回 false
    func feedTreat() -> Bool {
        guard let after = TigerRules.afterTreat(fullness) else { return false }
        fullness = after
        treatsFed += 1
        bond = min(100, bond + 2)
        mood = min(1, mood + 0.1)
        pet()
        return true
    }

    // MARK: - 帧率和姿势表

    var desiredFPS: Double {
        if room.hidden || !placed { return 0 }
        var fps: Double
        switch act {
        case .walk, .leap, .falling, .dragged: fps = 30
        case .crouch, .yawn, .happy, .groom: fps = 10
        case .stand, .sit: fps = 4
        case .loaf, .sleep: fps = 3
        }
        if isPressing { fps = max(fps, 20) }
        if !particles.isEmpty {
            fps = max(fps, particles.contains { $0.kind != .zzz } ? 20 : 6)
        }
        return fps
    }

    /// 某个动作在某个时刻画哪一帧（纯函数，测试也用它）
    nonisolated static func spriteKey(act: Act, t: Double, duration: Double, now: Double, facingLeft: Bool, walkedCells: Int) -> TigerKey {
        var key = TigerKey(pose: .stand, frame: 0, facingLeft: facingLeft)
        switch act {
        case .walk: key.pose = .walk; key.frame = (walkedCells / 3) % 4
        case .stand: key.pose = .stand; key.frame = Int(now * 0.9) % 2
        case .sit: key.pose = .sit; key.frame = Int(now * 0.7) % 2
        case .loaf: key.pose = .loaf; key.frame = Int(now * 0.6) % 2
        case .sleep: key.pose = .sleep; key.frame = Int(now * 0.5) % 2
        case .groom: key.pose = .groom; key.frame = Int(t * 4) % 2
        case .yawn: key.pose = .yawn; key.frame = t > duration * 0.3 && t < duration * 0.8 ? 1 : 0
        case .happy: key.pose = .happy; key.frame = Int(t * 3) % 2
        case .crouch: key.pose = .crouch; key.frame = Int(t * 6) % 2
        case .leap, .dragged, .falling: key.pose = .leap
        }
        return key
    }

    // MARK: - 画

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden, placed else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        canvasOrigin = NSPoint(x: (pos.x - CGFloat(TigerArtist.centerX) * ps).rounded(),
                               y: (pos.y - CGFloat(TigerArtist.foot) * ps).rounded())
        let key = Self.spriteKey(act: act, t: now - actStart, duration: actUntil - actStart, now: now,
                                 facingLeft: facingLeft, walkedCells: abs(Int((pos.x / ps).rounded(.down))))
        let sprite = book.sprite(key)
        if panel.frame.origin != canvasOrigin { panel.setFrameOrigin(canvasOrigin) }
        if !panel.isVisible { panel.orderFrontRegardless() }
        let signature = "\(key)"
        if signature != shownSignature || !particles.isEmpty {
            var items = [DrawItem(image: sprite.image, x: 0, y: 0)]
            for p in particles where p.age >= 0 {
                items.append(DrawItem(image: room.art.particle(p.kind), x: p.x.rounded(.down), y: p.y.rounded(.down),
                                      alpha: max(0, 1 - pow(p.age / p.life, 3))))
            }
            view.items = items
            view.needsDisplay = true
            shownSignature = signature
        }
        box = sprite.box
        panel.updatePassThrough(hitBox: sprite.box, origin: canvasOrigin, force: isPressing || act == .dragged)
    }

    // MARK: - 爱心、Zzz

    func spawnHearts(_ count: Int) {
        let b = box ?? GridBox(minX: 20, minY: 2, maxX: 50, maxY: 26)
        let x = facingLeft ? CGFloat(b.minX) + 6 : CGFloat(b.maxX) - 10
        for i in 0..<count {
            particles.append(Particle(kind: .heart, x: x + .random(in: -4...4), y: CGFloat(b.maxY) - 1,
                                      vx: .random(in: -1.5...1.5), vy: .random(in: 6...9),
                                      age: -CGFloat(i) * 0.18, life: .random(in: 1.0...1.4)))
        }
    }

    private func emitZzz(_ now: CFTimeInterval) {
        guard now >= nextZzzAt, let b = box else { return }
        nextZzzAt = now + 2.6
        let x = facingLeft ? CGFloat(b.minX) + 2 : CGFloat(b.maxX) - 8
        particles.append(Particle(kind: .zzz, x: x, y: CGFloat(b.maxY) - 1,
                                  vx: facingLeft ? -1.2 : 1.2, vy: 2.6, age: 0, life: 2.8))
    }

    private func updateParticles(dt: CGFloat) {
        guard !particles.isEmpty else { return }
        for i in particles.indices {
            particles[i].age += dt
            if particles[i].age > 0 {
                particles[i].x += particles[i].vx * dt
                particles[i].y += particles[i].vy * dt
            }
        }
        particles.removeAll { $0.age >= $0.life }
    }

    // MARK: - 鼠标：单击摸它，按住拎起来，滚轮挠下巴，右键弹面板

    func pixelMouseDown(_ view: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
        drag.reset(p, CACurrentMediaTime())
    }

    func pixelMouseDragged(_ view: PixelView, to p: CGPoint) {
        guard isPressing else { return }
        let now = CACurrentMediaTime()
        if act != .dragged {
            guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) > 6 else { return }
            targetX = nil
            pounceToy = nil
            set(.dragged, now, 3600)
            room.loop?.refreshTimer(now)
        }
        // 拎着后脖子：鼠标在头后面一点
        pos = CGPoint(x: p.x - (facingLeft ? -12 : 12) * ps, y: p.y - 18 * ps)
        drag.add(p, now)
        render(now: now, hidden: room.hidden)
    }

    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        let now = CACurrentMediaTime()
        if act == .dragged {
            let v = drag.throwVelocity
            vel = CGVector(dx: clamp(v.dx * 0.5, -320, 320), dy: clamp(v.dy * 0.4, -200, 260))
            set(.falling, now, 10)
            room.requestFrame()
            return
        }
        if hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 8 { onClick?(self) }
    }

    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        onRightClick?(self)
    }

    /// 滚轮：挠下巴
    func pixelScroll(_ view: PixelView, deltaY: CGFloat) {
        rubAmount += abs(deltaY)
        guard rubAmount > 24 else { return }
        rubAmount = 0
        pet()
    }

    private func stepFall(_ now: CFTimeInterval, dt: CGFloat, floor: Floor, lo: CGFloat, hi: CGFloat) {
        vel.dy = max(vel.dy - Physics.gravity * dt, -Physics.maxFallSpeed)
        vel.dx *= max(0, 1 - 1.5 * dt)
        pos.x += vel.dx * dt
        pos.y += vel.dy * dt
        if pos.x < lo { pos.x = lo; vel.dx = abs(vel.dx) * 0.3 }
        if pos.x > hi { pos.x = hi; vel.dx = -abs(vel.dx) * 0.3 }
        guard pos.y <= floor.y else { return }
        // 四只脚稳稳落地，甩甩尾巴
        pos.y = floor.y
        vel = .zero
        set(.stand, now, 1.5)
    }

    /// 要离开桌面了：收起窗口
    func removeFromDesk() {
        panel.orderOut(nil)
    }
}
