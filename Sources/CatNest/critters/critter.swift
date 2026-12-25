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

/// 一只小鸟 / 仓鼠的存档记录（新加的字段都要给默认值，老存档才读得出来）
struct CritterRecord: Codable {
    var id = UUID()
    var kind: CritterKind
    var name: String
    var look = 0                        // 第几种毛色（见 CritterLook）
    var adoptedAt = Date()
    var fullness: Double? = nil         // 饱不饱（0...1）
    var mood: Double? = nil             // 心情（0...1）
    var bond: Double? = nil             // 亲密度（0...100）
    var treatsFed: Int? = nil           // 一共喂过几次零食
}

/// 养小动物的规则（纯函数，测试直接用）
enum CritterRules {
    /// 每种最多养几只
    static let maxEach = 2
    /// 大约 6 小时从饱到饿
    static let hungerPerSecond = 1.0 / (6 * 3600)

    /// 再领养一只要多少小鱼干；满了就是 nil
    static func price(_ kind: CritterKind, owned: Int) -> Int? {
        let prices = kind == .bird ? [110, 160] : [80, 130]
        return owned >= 0 && owned < min(maxEach, prices.count) ? prices[owned] : nil
    }

    /// 吃一口零食以后有多饱；太饱了（> 0.9）就不吃了
    static func afterTreat(_ fullness: Double) -> Double? {
        fullness > 0.9 ? nil : min(1, fullness + 0.4)
    }

    /// 挑下一件事时看的情况
    struct Context {
        var calm = false            // 安静模式
        var daytime = true
        var onGround = true         // 站在地上（不在站架、爬架、窗口上，也不在笼子里）
    }

    /// 每件事的权重。小鸟白天爱飞爱唱，仓鼠晚上更有精神
    static func weights(_ kind: CritterKind, _ c: Context) -> [(Double, Critter.Act)] {
        if c.calm { return [(50, .sleep), (30, .idle), (15, .groom)] }
        switch kind {
        case .bird:
            return [(c.daytime ? 20 : 8, .fly), (c.onGround ? 22 : 0, .move), (16, .idle), (c.daytime ? 14 : 3, .sing),
                    (12, .groom), (c.onGround ? 14 : 0, .eat), (c.daytime ? 5 : 26, .sleep)]
        case .hamster:
            return [(22, .move), (10, .idle), (14, .eat), (10, .groom), (5, .sing),
                    (c.daytime ? 12 : 24, .wheel), (c.daytime ? 18 : 7, .sleep)]
        }
    }

    /// 整理模式：少飞、少走、少睡，别的照常
    static func neat(_ o: (Double, Critter.Act)) -> (Double, Critter.Act) {
        switch o.1 {
        case .fly, .move, .sleep: return (o.0 * 0.2, o.1)
        default: return o
        }
    }

    /// 飞一段要多久（秒），p 是飞到哪了（0...1）时在直线上面多高
    static func flightTime(distance: Double) -> Double { min(4, max(0.5, distance / 230)) }
    static func flightArc(_ p: Double, distance: Double) -> Double {
        sin(min(1, max(0, p)) * .pi) * min(70, max(18, distance * 0.18))
    }
}

/// 桌面上的一只小鸟或仓鼠。状态、每帧、窗口、画面、鼠标都在这里
@MainActor
final class Critter: PixelMouseHandler {
    /// 现在在干什么
    enum Act: Hashable, CaseIterable {
        case idle           // 待着，东张西望
        case move           // 小鸟一蹦一蹦、仓鼠小跑
        case eat            // 啄地 / 啃瓜子
        case groom          // 梳毛 / 洗脸
        case sleep
        case sing           // 小鸟唱歌；仓鼠站起来闻一闻
        case wheel          // 仓鼠在笼子里跑轮
        case fly            // 小鸟飞
        case happy          // 被摸了，眯眼笑
        case dragged        // 被你捧着
        case falling        // 仓鼠被放下来，往下掉
    }

    /// 站在哪里
    enum Place: Equatable {
        case ground(CGFloat)                    // 地面上的 x
        case home                               // 小鸟的吊笼 / 仓鼠的笼子
        case branch(PetHomeKind, Int)           // 垂下来的树枝：哪一根、第几个位置
        case tree(Int, CGFloat)                 // 猫爬架第几层、离爬架中心多远
        case window(CGWindowID, CGFloat)        // 别的窗口顶上、离窗口左边多远
    }

    let id: UUID
    let kind: CritterKind
    let look: Int
    var name: String
    let adoptedAt: Date
    unowned let room: Playroom
    let book: CritterArtBook
    let ps = CatCanvas.pixelSize
    var touring = false                 // 正在游乐屋里玩

    var fullness: Double
    var mood: Double
    var bond: Double
    var treatsFed: Int

    var onClick: (@MainActor (Critter) -> Void)?
    var onRightClick: (@MainActor (Critter) -> Void)?

    var pos = CGPoint.zero              // 脚底中间（全局屏幕坐标）
    private var vel = CGVector.zero
    private(set) var facingLeft = false
    private(set) var placed = false
    private(set) var act: Act = .idle
    private(set) var place: Place = .ground(0)
    private var actStart: CFTimeInterval = 0
    private var actUntil: CFTimeInterval = 0
    private var nextAct: Act?           // 走到 / 飞到以后做什么
    private var targetX: CGFloat?
    private var goingHome = false       // 仓鼠正往笼子走
    private var hurried = false         // 被猫吓到，跑快一点
    private var flightFrom = CGPoint.zero
    private var lastFloor = Floor(y: 0, minX: 0, maxX: 0)
    private var recentActs: [Act] = []

    private var particles: [Particle] = []
    private var nextParticleAt: CFTimeInterval = 0
    private var rubAmount: CGFloat = 0

    private let panel: PetPanel
    private let view: PixelView
    private let canvasSize: NSSize
    private var canvasOrigin = NSPoint.zero
    private var box: GridBox?
    private var shownKey: CritterKey?
    private var hadParticles = false
    private var isPressing = false
    private var pressPoint = CGPoint.zero
    private var drag = DragTracker()

    /// 窗口比小动物高 8 格，给爱心、音符留地方
    static let headroom = 8

    init(record r: CritterRecord, room: Playroom) {
        id = r.id
        kind = r.kind
        look = r.look
        name = r.name
        adoptedAt = r.adoptedAt
        self.room = room
        book = CritterArtBook(kind: r.kind, look: r.look, base: room.art.palette)
        fullness = min(max(r.fullness ?? 0.8, 0), 1)
        mood = min(max(r.mood ?? 0.7, 0), 1)
        bond = min(max(r.bond ?? 0, 0), 100)
        treatsFed = r.treatsFed ?? 0
        let size = NSSize(width: CGFloat(CritterArtist.width) * CatCanvas.pixelSize,
                          height: CGFloat(CritterArtist.height + Self.headroom) * CatCanvas.pixelSize)
        canvasSize = size
        panel = PetPanel(size: size, level: PetPanel.Layer.cat)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
    }

    var record: CritterRecord {
        CritterRecord(id: id, kind: kind, name: name, look: look, adoptedAt: adoptedAt,
                      fullness: fullness, mood: mood, bond: bond, treatsFed: treatsFed)
    }

    var isHungry: Bool { fullness < 0.3 }
    private var isCalm: Bool { room.loop?.calmMode == true && !room.neatMode }      // 整理模式里醒着
    private var onGround: Bool { if case .ground = place { return true } else { return false } }

    /// 在屏幕上实际占的范围
    var spriteFrame: CGRect {
        let f = CGRect(origin: canvasOrigin, size: canvasSize)
        guard let b = box else { return f }
        return CGRect(x: f.minX + CGFloat(b.minX) * ps, y: f.minY + CGFloat(b.minY) * ps,
                      width: CGFloat(b.width) * ps, height: CGFloat(b.height) * ps)
    }

    var moodText: String {
        if act == .sleep { return L10n.tr("Snoozing", "睡着了", "睡著了") }
        if act == .wheel { return L10n.tr("Running!", "正在跑轮", "正在跑輪") }
        if isHungry { return L10n.tr("Peckish", "有点饿", "有點餓") }
        if mood > 0.75 { return L10n.tr("Very happy", "很开心", "很開心") }
        if mood < 0.35 { return L10n.tr("A bit lonely", "有点寂寞", "有點寂寞") }
        return L10n.tr("Content", "挺自在", "挺自在")
    }

    /// 猫会走过来看；在地上的时候偶尔追两步，它会先溜掉
    var attractions: [Attraction] {
        guard placed, !room.hidden, !room.isTucked(id), act != .dragged, act != .falling, act != .fly else { return [] }
        switch place {
        case .tree, .window, .branch: return []          // 太高了，看不清
        case .home:
            return [Attraction(id: "critter-\(id.uuidString)", x: pos.x, weight: 4)]
        case .ground:
            return [Attraction(id: "critter-\(id.uuidString)", x: pos.x, weight: 6,
                               onChase: { [weak self] cat in self?.flee(from: cat) })]
        }
    }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat, floor: Floor) {
        fullness = max(0, fullness - CritterRules.hungerPerSecond * Double(dt) * (act == .sleep ? 0.6 : 1))
        let moodFloor = isHungry ? 0.3 : 0.5
        if mood > moodFloor { mood = max(moodFloor, mood - Double(dt) / 3000) }
        updateParticles(dt: dt)
        lastFloor = floor
        let (lo, hi) = walkRange(floor)
        if !placed {
            pos = CGPoint(x: .random(in: lo...hi), y: floor.y)
            place = .ground(pos.x)
            placed = true
            facingLeft = Bool.random()
            set(.idle, now, 2)
        }
        switch act {
        case .dragged: return
        case .falling: stepFall(now, dt: dt, floor: floor, lo: lo, hi: hi); return
        case .fly where !touring: stepFlight(now); return
        default: break
        }
        if touring { return }                   // 在游乐屋里玩：位置由游乐屋管（见 Playhouse.swift）
        // 站的地方还在不在：跟着它走；没了就飞走 / 掉下去
        guard let p = spot(place) else {
            leavePerch(now)
            return
        }
        if kind == .bird, abs(p.y - pos.y) > 60 || abs(p.x - pos.x) > 120 {     // 站的地方突然挪远了：飞过去
            fly(to: place, then: .idle, now)
            return
        }
        if onGround, pos.y > p.y + 2 {          // 地面变低了（关了游乐场、进了全屏）
            vel = .zero
            set(.falling, now, 10)
            return
        }
        pos = p
        if onGround {
            let x = min(max(pos.x, lo), hi)
            if x != pos.x { pos.x = x; place = .ground(x) }
        }
        switch act {
        case .move:
            stepMove(now, dt: dt)
        case .wheel:
            room.home(.hamsterCage)?.spin = Int(now * 10) % 4
            if now >= actUntil { decide(now) }
        case .sleep:
            if now >= nextParticleAt {
                nextParticleAt = now + 2.8
                emit(.zzz, vx: facingLeft ? -1 : 1, vy: 2.6, life: 2.6)
            }
            if now >= actUntil { set(.groom, now, 2) }
        case .sing:
            if kind == .bird, now >= nextParticleAt {
                nextParticleAt = now + 0.7
                emit(.note, vx: facingLeft ? -2.5 : 2.5, vy: 5, life: 1.3)
            }
            if now >= actUntil { decide(now) }
        default:
            if now >= actUntil { decide(now) }
        }
    }

    private func walkRange(_ floor: Floor) -> (CGFloat, CGFloat) {
        let half = 9 * ps
        let lo = floor.minX + half, hi = floor.maxX - half
        return hi < lo ? ((lo + hi) / 2, (lo + hi) / 2) : (lo, hi)
    }

    private func set(_ a: Act, _ now: CFTimeInterval, _ duration: Double) {
        act = a
        actStart = now
        actUntil = now + duration
    }

    /// 同一种里排第几（两只鸟在笼子里一左一右）
    private var slot: Int { room.critters.filter { $0.kind == kind }.firstIndex { $0 === self } ?? 0 }

    /// 某个地方现在的屏幕坐标；不在了（窗口关了、爬架拆了）就是 nil
    private func spot(_ p: Place) -> CGPoint? {
        switch p {
        case .ground(let x):
            return CGPoint(x: x, y: lastFloor.y)
        case .home:
            guard let h = room.home(kind == .bird ? .birdPerch : .hamsterCage), h.placed else { return nil }
            if kind == .bird {
                let rows = CGFloat(PetHomeArt.perchRow + 1 - PetHomeArt.foot)
                return CGPoint(x: h.pos.x + (slot == 0 ? -8 : 8) * h.ps, y: h.pos.y + rows * h.ps)
            }
            if act == .wheel {
                let w = PetHomeArt.wheel
                return CGPoint(x: h.pos.x + CGFloat(w.x - PetHomeArt.cx) * h.ps,
                               y: h.pos.y + CGFloat(w.y - w.r + 1 - PetHomeArt.foot) * h.ps)
            }
            return CGPoint(x: h.pos.x + (slot == 0 ? -6 : 5) * h.ps, y: h.pos.y + CGFloat(PetHomeArt.beddingRows) * h.ps)
        case .branch(let k, let i):
            guard let h = room.home(k), h.placed else { return nil }
            return h.point(Double(PetHomeArt.branchSpot(k, i)), Double(PetHomeArt.branchRow + 1 - PetHomeArt.foot))
        case .tree(let id, let dx):
            guard room.tree.exists, let s = room.tree.spot(id) else { return nil }
            return CGPoint(x: room.tree.pos.x + dx, y: room.tree.pos.y + CGFloat(s.y - ToyArtist.foot) * room.tree.ps)
        case .window(let wid, let dx):
            guard let w = WindowScanner.visibleWindows().first(where: { $0.id == wid }), w.canBePerch,
                  dx < w.frame.width else { return nil }
            return CGPoint(x: w.frame.minX + dx, y: w.frame.maxY)
        }
    }

    // MARK: - 想做什么

    private func decide(_ now: CFTimeInterval) {
        hurried = false
        // 安静模式 / 专注：先回家，再睡
        if isCalm, place != .home, spot(.home) != nil {
            goHome(then: .sleep, now)
            return
        }
        // 整理模式：大多待在笼子里，醒着，偶尔出来转一转
        if room.neatMode, place != .home, spot(.home) != nil, Double.random(in: 0..<1) < 0.6 {
            goHome(then: .idle, now)
            return
        }
        let hour = Calendar.current.component(.hour, from: Date())
        let ctx = CritterRules.Context(calm: isCalm, daytime: hour >= 7 && hour < 20, onGround: onGround)
        let options = CritterRules.weights(kind, ctx).map { room.neatMode ? CritterRules.neat($0) : $0 }.map { (recentActs.contains($0.1) ? $0.0 * 0.4 : $0.0, $0.1) }
        let chosen = pick(options)
        recentActs.append(chosen)
        if recentActs.count > 3 { recentActs.removeFirst() }
        begin(chosen, now)
    }

    /// 开关整理模式时：马上重新想想要干嘛
    func settle(_ now: CFTimeInterval) {
        guard !touring else { return }
        switch act {
        case .dragged, .falling, .fly: return
        default:
            stopPlans()
            set(.idle, now, .random(in: 0.2...1.2))
        }
    }

    private func pick(_ options: [(Double, Act)]) -> Act {
        let total = options.reduce(0.0) { $0 + max(0, $1.0) }
        var r = Double.random(in: 0..<max(total, 0.0001))
        for (w, a) in options {
            r -= max(0, w)
            if r < 0 { return a }
        }
        return .idle
    }

    private func begin(_ a: Act, _ now: CFTimeInterval) {
        nextParticleAt = now + 0.3
        switch a {
        case .move:
            let (lo, hi) = walkRange(lastFloor)
            let reach: CGFloat = kind == .bird ? 90 : 260
            stepOut()
            walk(to: min(max(pos.x + .random(in: -reach...reach), lo), hi), then: kind == .bird && Bool.random() ? .eat : .idle, now)
        case .fly:
            fly(to: pickPerch(), then: .idle, now)
        case .sleep:
            if place != .home, spot(.home) != nil { goHome(then: .sleep, now) } else { set(.sleep, now, .random(in: 40...120)) }
        case .wheel:
            guard spot(.home) != nil, !wheelTaken else { set(.idle, now, 3); return }
            if place != .home { goHome(then: .wheel, now) } else {
                facingLeft = false
                set(.wheel, now, .random(in: 8...20))
            }
        case .idle:
            if Double.random(in: 0..<1) < 0.4 { facingLeft.toggle() }
            set(.idle, now, .random(in: 2...6))
        case .eat: set(.eat, now, .random(in: 3...6))
        case .groom: set(.groom, now, .random(in: 2.5...5))
        case .sing: set(.sing, now, .random(in: 2...5))
        default: set(a, now, 2)
        }
    }

    private var wheelTaken: Bool {
        room.critters.contains { $0 !== self && $0.kind == .hamster && ($0.act == .wheel || $0.nextAct == .wheel) }
    }

    /// 从笼子里出来，站回地面
    private func stepOut() {
        if !onGround { place = .ground(pos.x) }
        pos.y = lastFloor.y
    }

    private func goHome(then a: Act, _ now: CFTimeInterval) {
        if kind == .bird {
            fly(to: .home, then: a, now)
        } else if let h = spot(.home) {
            stepOut()
            goingHome = true
            walk(to: h.x, then: a, now)
        }
    }

    /// 站的地方没了
    private func leavePerch(_ now: CFTimeInterval) {
        if kind == .bird {
            fly(to: pickPerch(), then: .idle, now)
        } else {
            place = .ground(pos.x)
            vel = .zero
            set(.falling, now, 10)
        }
    }

    /// 猫追过来了：小鸟飞到高处，仓鼠一溜烟跑回笼子
    private func flee(from cat: CatController) {
        let now = CACurrentMediaTime()
        guard onGround, act != .dragged, act != .falling, act != .fly else { return }
        if kind == .bird {
            fly(to: pickPerch(high: true), then: .idle, now)
        } else if let h = spot(.home), (h.x < pos.x) == (cat.pos.x > pos.x) || abs(h.x - pos.x) < 60 {
            goHome(then: .idle, now)
        } else {
            let (lo, hi) = walkRange(lastFloor)
            walk(to: min(max(pos.x + (cat.pos.x < pos.x ? 260 : -260), lo), hi), then: .sing, now)
        }
        hurried = true
        room.requestFrame()
    }

    // MARK: - 去游乐屋、右键面板上的按钮（见 Playhouse.swift）

    var isNapping: Bool { act == .sleep }
    var isFreeToPlay: Bool {
        guard placed, onGround || place == .home else { return false }
        return act == .idle || act == .groom
    }

    var canGoHome: Bool { place != .home && spot(.home) != nil }

    var canBeGuided: Bool { placed && act != .dragged && act != .falling && (act != .fly || touring) }

    func stroll(to x: CGFloat, _ now: CFTimeInterval) {
        stopPlans()
        if kind == .bird {
            fly(to: .ground(x), then: .idle, now)
        } else {
            stepOut()
            walk(to: x, then: .idle, now)
        }
    }

    func tourPose(_ s: TourSpot, _ now: CFTimeInterval) {
        facingLeft = s.facingLeft
        place = .ground(pos.x)
        let want: Act
        switch s.motion {
        case .walk, .climb: want = .move
        case .fly: want = .fly
        case .rest: want = kind == .bird ? .sing : .groom
        case .slide: want = .happy
        case .stay: want = .idle
        }
        if act != want { set(want, now, 60) }
    }

    func endTour(held: Bool, _ now: CFTimeInterval) {
        guard !held else { return }
        stopPlans()
        place = .ground(pos.x)
        mood = min(1, mood + 0.08)
        spawnHearts(1)
        set(.idle, now, 2)
    }

    func prepareToHide(_ now: CFTimeInterval) {
        stopPlans()
        if act == .fly || act == .falling { place = .ground(pos.x) }
        set(.idle, now, 2)
    }

    func playNow(_ now: CFTimeInterval) {
        guard canBeGuided, !touring else { return }
        stopPlans()
        begin(kind == .bird ? .fly : .wheel, now)
        room.requestFrame()
    }

    func goHomeNow(_ now: CFTimeInterval) {
        guard canBeGuided, !touring, place != .home, spot(.home) != nil else { return }
        stopPlans()
        goHome(then: .sleep, now)
        room.requestFrame()
    }

    // MARK: - 走路 / 蹦

    private var speed: CGFloat {
        let v: CGFloat = kind == .bird ? 34 : 62
        return hurried ? v * 2.4 : v
    }

    private func walk(to x: CGFloat, then a: Act, _ now: CFTimeInterval) {
        targetX = x
        nextAct = a
        facingLeft = x < pos.x
        set(.move, now, Double(abs(x - pos.x) / speed) * 1.5 + 2)
    }

    private func stepMove(_ now: CFTimeInterval, dt: CGFloat) {
        // 笼子可能正被你拖着走：一直朝它现在的位置去
        if goingHome, let h = spot(.home) { targetX = h.x }
        guard let tx = targetX else { decide(now); return }
        let len = speed * dt, dx = tx - pos.x
        if abs(dx) > len, now < actUntil {
            facingLeft = dx < 0
            pos.x += dx > 0 ? len : -len
            place = .ground(pos.x)
            return
        }
        let arrived = abs(dx) <= len, a = nextAct ?? .idle
        targetX = nil
        nextAct = nil
        hurried = false
        if goingHome, arrived { place = .home }
        goingHome = false
        begin(a == .sleep && place != .home ? .idle : a, now)
    }

    // MARK: - 飞

    /// 挑一个落脚的地方：鸟笼、垂下来的树枝、猫爬架没人的那几层、窗口顶上，有时候落到地上
    private func pickPerch(high: Bool = false) -> Place {
        var list: [(Double, Place)] = []
        if place != .home, spot(.home) != nil { list.append((3, .home)) }
        for k in PetHomeKind.branches {
            for i in 0..<2 {
                let p = Place.branch(k, i)
                if p != place, spot(p) != nil, !room.critters.contains(where: { $0 !== self && $0.place == p }) { list.append((1.5, p)) }
            }
        }
        for s in room.tree.spots where room.tree.exists && s.kind != .condo && s.kind != .hammock && room.tree.occupant(of: s.id) == nil {
            let col = Int.random(in: s.minX...s.maxX)
            // 爬架的中心线：左右站的范围是按画布格子算的
            list.append((1.2, .tree(s.id, CGFloat(col - CatTree.anchorX) * room.tree.ps)))
        }
        if let w = windowPerch() { list.append((3, w)) }
        if !high || list.isEmpty {
            let (lo, hi) = walkRange(lastFloor)
            list.append((3, .ground(.random(in: lo...hi))))
        }
        let total = list.reduce(0.0) { $0 + $1.0 }
        var r = Double.random(in: 0..<total)
        for (w, p) in list {
            r -= w
            if r < 0 { return p }
        }
        return list[0].1
    }

    /// 最前面那个窗口的顶上（没被挡住、不会钻进菜单栏）
    private func windowPerch() -> Place? {
        let list = WindowScanner.visibleWindows()
        guard let i = list.firstIndex(where: { $0.isNormal }), list[i].canBePerch else { return nil }
        let w = list[i], top = w.frame.maxY
        guard let vf = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: w.frame.midX, y: top - 3)) })?.visibleFrame,
              top > lastFloor.y + 60, top + 24 * ps <= vf.maxY,
              let range = Terrain.safePerchRange(windowFrame: w.frame, visibleFrame: vf, halfWidth: 12 * ps) else { return nil }
        for _ in 0..<5 {
            let x = CGFloat.random(in: range)
            if !WindowScanner.isCovered(CGPoint(x: x, y: top - 3), before: i, in: list) { return .window(w.id, x - w.frame.minX) }
        }
        return nil
    }

    private func fly(to p: Place, then a: Act, _ now: CFTimeInterval) {
        targetX = nil
        nextAct = a
        flightFrom = pos
        place = p
        let to = spot(p) ?? CGPoint(x: pos.x, y: lastFloor.y)
        let dist = Double(hypot(to.x - pos.x, to.y - pos.y))
        set(.fly, now, CritterRules.flightTime(distance: dist))
        if abs(to.x - pos.x) > 2 { facingLeft = to.x < pos.x }
    }

    private func stepFlight(_ now: CFTimeInterval) {
        guard let to = spot(place) else {               // 飞到一半，落脚的地方没了：改去别处
            let (lo, hi) = walkRange(lastFloor)
            fly(to: .ground(min(max(pos.x, lo), hi)), then: .idle, now)
            return
        }
        let p = min(1, (now - actStart) / max(0.05, actUntil - actStart))
        let e = CGFloat(p * p * (3 - 2 * p))            // 起飞和落地都慢一点
        let dist = Double(hypot(to.x - flightFrom.x, to.y - flightFrom.y))
        pos = CGPoint(x: flightFrom.x + (to.x - flightFrom.x) * e,
                      y: flightFrom.y + (to.y - flightFrom.y) * e + CGFloat(CritterRules.flightArc(p, distance: dist)))
        guard p >= 1 else { return }
        pos = to
        let a = nextAct ?? .idle
        nextAct = nil
        begin(a, now)
    }

    // MARK: - 被照顾

    /// 摸摸：眯眼笑，冒爱心
    func pet() {
        guard act != .dragged, act != .falling, act != .fly else { return }
        let now = CACurrentMediaTime()
        stopPlans()
        bond = min(100, bond + 1)
        mood = min(1, mood + 0.08)
        set(.happy, now, 2)
        spawnHearts(2)
        room.requestFrame()
    }

    /// 喂零食。吃饱了就返回 false
    func feedTreat() -> Bool {
        guard let after = CritterRules.afterTreat(fullness) else { return false }
        fullness = after
        treatsFed += 1
        bond = min(100, bond + 2)
        mood = min(1, mood + 0.1)
        spawnHearts(2)
        if act != .dragged, act != .falling, act != .fly {
            stopPlans()
            set(.eat, CACurrentMediaTime(), 4)
        }
        room.requestFrame()
        return true
    }

    private func stopPlans() {
        targetX = nil
        nextAct = nil
        goingHome = false
        hurried = false
    }

    // MARK: - 帧率和姿势表

    var desiredFPS: Double {
        if room.hidden || !placed { return 0 }
        var fps: Double
        switch act {
        case .move, .fly, .falling, .dragged: fps = 30
        case .wheel: fps = 12
        case .eat, .sing, .groom, .happy: fps = 8
        case .idle: fps = 4
        case .sleep: fps = 3
        }
        if case .window = place { fps = max(fps, 10) }          // 窗口可能正被拖着走
        if isPressing { fps = max(fps, 20) }
        if !particles.isEmpty { fps = max(fps, act == .sleep ? 6 : 20) }
        return fps
    }

    /// 某个动作在某个时刻画哪一帧（纯函数，测试也用它）
    nonisolated static func spriteKey(kind: CritterKind, act: Act, t: Double, now: Double, facingLeft: Bool) -> CritterKey {
        var key = CritterKey(kind: kind, facingLeft: facingLeft)
        func frame(_ speed: Double, _ n: Int) -> Int { Int(max(0, t) * speed) % n }
        switch act {
        case .idle: key.pose = .stand; key.frame = Int(now * 0.9) % 2
        case .move: key.pose = .move; key.frame = frame(10, 4)
        case .wheel: key.pose = .move; key.frame = frame(14, 4)
        case .eat: key.pose = .eat; key.frame = frame(4, 2)
        case .groom: key.pose = .groom; key.frame = frame(4, 2)
        case .sleep: key.pose = .sleep; key.frame = Int(now * 0.6) % 2
        case .sing: key.pose = .sing; key.frame = frame(3, 2)
        case .happy: key.pose = .happy; key.frame = frame(4, 2)
        case .fly: key.pose = .air; key.frame = frame(14, 4)
        case .dragged, .falling: key.pose = .air; key.frame = frame(8, 4)
        }
        return key
    }

    // MARK: - 画

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden, placed else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        canvasOrigin = NSPoint(x: (pos.x - CGFloat(CritterArtist.centerX) * ps).rounded(),
                               y: (pos.y - CGFloat(CritterArtist.foot) * ps).rounded())
        let key = Self.spriteKey(kind: kind, act: act, t: now - actStart, now: now, facingLeft: facingLeft)
        let sprite = book.sprite(key)
        if panel.frame.origin != canvasOrigin { panel.setFrameOrigin(canvasOrigin) }
        if !panel.isVisible { panel.orderFrontRegardless() }
        if key != shownKey || !particles.isEmpty || hadParticles {
            var items = [DrawItem(image: sprite.image, x: 0, y: 0)]
            for p in particles where p.age >= 0 {
                items.append(DrawItem(image: room.art.particle(p.kind), x: p.x.rounded(.down), y: p.y.rounded(.down),
                                      alpha: max(0, 1 - pow(p.age / p.life, 3))))
            }
            view.items = items
            view.needsDisplay = true
            shownKey = key
            hadParticles = !particles.isEmpty
        }
        box = sprite.box
        panel.updatePassThrough(hitBox: sprite.box, origin: canvasOrigin, force: isPressing || act == .dragged)
    }

    // MARK: - 爱心、Zzz、音符

    private func emit(_ k: Particle.Kind, vx: CGFloat, vy: CGFloat, life: CGFloat, delay: CGFloat = 0, jitter: CGFloat = 0) {
        let b = box ?? GridBox(minX: 6, minY: 1, maxX: 20, maxY: 16)
        let x = facingLeft ? CGFloat(b.minX) + 1 : CGFloat(b.maxX) - 7
        particles.append(Particle(kind: k, x: x + .random(in: -jitter...jitter), y: CGFloat(b.maxY),
                                  vx: vx, vy: vy, age: -delay, life: life))
    }

    private func spawnHearts(_ count: Int) {
        for i in 0..<count {
            emit(.heart, vx: .random(in: -1.5...1.5), vy: .random(in: 5...7), life: 1.1, delay: CGFloat(i) * 0.18, jitter: 3)
        }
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

    // MARK: - 鼠标：单击摸它，按住捧起来，滚轮挠挠头，右键弹面板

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
            stopPlans()
            place = .ground(pos.x)
            set(.dragged, now, 3600)
            room.loop?.refreshTimer(now)
        }
        pos = CGPoint(x: p.x, y: p.y - 9 * ps)
        drag.add(p, now)
        render(now: now, hidden: room.hidden)
    }

    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        let now = CACurrentMediaTime()
        guard act == .dragged else {
            if hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 8 { onClick?(self) }
            return
        }
        let (lo, hi) = walkRange(lastFloor)
        let x = min(max(pos.x, lo), hi)
        if let h = spot(.home), abs(h.x - pos.x) < 20 * ps, pos.y > h.y - 12 * ps, pos.y < h.y + 24 * ps {
            // 直接放回家里
            place = .home
            if kind == .bird { fly(to: .home, then: .idle, now) } else { set(.idle, now, 3) }
        } else if kind == .bird {
            fly(to: .ground(x), then: .idle, now)       // 松手：扑扇着翅膀落下来
        } else {
            let v = drag.throwVelocity
            place = .ground(x)
            vel = CGVector(dx: clamp(v.dx * 0.3, -160, 160), dy: clamp(v.dy * 0.2, -120, 120))
            set(.falling, now, 10)
        }
        room.requestFrame()
    }

    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        onRightClick?(self)
    }

    /// 滚轮：挠挠头
    func pixelScroll(_ view: PixelView, deltaY: CGFloat) {
        rubAmount += abs(deltaY)
        guard rubAmount > 24 else { return }
        rubAmount = 0
        pet()
    }

    private func stepFall(_ now: CFTimeInterval, dt: CGFloat, floor: Floor, lo: CGFloat, hi: CGFloat) {
        // 小鸟会扇翅膀，落得慢
        vel.dy = max(vel.dy - Physics.gravity * dt, kind == .bird ? -120 : -Physics.maxFallSpeed)
        pos.x = min(max(pos.x + vel.dx * dt, lo), hi)
        pos.y += vel.dy * dt
        place = .ground(pos.x)
        guard pos.y <= floor.y else { return }
        pos.y = floor.y
        vel = .zero
        set(.idle, now, 1.5)
    }
}
