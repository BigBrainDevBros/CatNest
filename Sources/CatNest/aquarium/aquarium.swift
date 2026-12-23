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

/// 鱼缸里能养的水生动物（rawValue 会写进存档，不要改名字）
enum AquaSpecies: String, Codable, CaseIterable {
    case goldfish, clownfish, orca, axolotl, turtle, jellyfish

    var displayName: String {
        switch self {
        case .goldfish: return L10n.tr("Goldfish", "金鱼", "金魚")
        case .clownfish: return L10n.tr("Clownfish", "小丑鱼", "小丑魚")
        case .orca: return L10n.tr("Baby Orca", "小虎鲸", "小虎鯨")
        case .axolotl: return L10n.tr("Axolotl", "六角恐龙", "六角恐龍")
        case .turtle: return L10n.tr("Little Turtle", "小乌龟", "小烏龜")
        case .jellyfish: return L10n.tr("Jellyfish", "小水母", "小水母")
        }
    }

    /// 商店里多少小鱼干
    var price: Int {
        switch self {
        case .goldfish: return 30
        case .clownfish: return 45
        case .jellyfish: return 60
        case .axolotl: return 70
        case .turtle: return 85
        case .orca: return 260
        }
    }

    /// 鱼缸至少要几级才放得下（虎鲸只能住大鱼缸）
    var minLevel: Int {
        switch self {
        case .orca: return 3
        case .turtle: return 2
        default: return 1
        }
    }

    /// 一个鱼缸里最多几只；nil = 不限（只受鱼缸容量限制）
    var maxCount: Int? { self == .orca ? 1 : nil }
}

/// 鱼缸里的一只水生动物
struct AquaCreature: Codable {
    var id = UUID()
    var name: String
    var species: AquaSpecies
    var adoptedAt = Date()
    var meals: Int? = nil           // 一共吃过几片鱼食（老存档没有）
}

/// 鱼缸的存档（nil = 还没有鱼缸）
struct AquariumState: Codable {
    var level = 1
    var offsetX: Double? = nil          // 你拖动过的话，离默认位置多远
    var creatures: [AquaCreature] = []

    /// 开局选了"鱼缸"时送的：一个小鱼缸和两条金鱼
    static func starter(names: [String]) -> AquariumState {
        let a = names.first ?? "Bubbles", b = names.dropFirst().first ?? "Goldie"
        return AquariumState(creatures: [AquaCreature(name: a, species: .goldfish),
                                         AquaCreature(name: b, species: .goldfish)])
    }

    /// 某种动物现在有几只
    func count(of species: AquaSpecies) -> Int {
        creatures.filter { $0.species == species }.count
    }
}

// 自己写解码：缺的字段用默认值；不认识的动物（比如以后的新品种）直接跳过，不让整个存档读不出来。
// 写在 extension 里，自动生成的"逐个成员初始化方法"就还在。
extension AquaCreature {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Bubbles"
        species = try c.decode(AquaSpecies.self, forKey: .species)
        adoptedAt = try c.decodeIfPresent(Date.self, forKey: .adoptedAt) ?? Date()
        meals = try c.decodeIfPresent(Int.self, forKey: .meals)
    }
}

extension AquariumState {
    /// 包一层：解码失败的那一只就是 nil
    private struct Maybe: Decodable {
        let value: AquaCreature?
        init(from decoder: Decoder) throws { value = try? AquaCreature(from: decoder) }
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        level = try c.decodeIfPresent(Int.self, forKey: .level) ?? 1
        offsetX = try c.decodeIfPresent(Double.self, forKey: .offsetX)
        let list = try c.decodeIfPresent([Maybe].self, forKey: .creatures) ?? []
        creatures = list.compactMap { $0.value }
    }
}

/// 鱼缸的规则：几级、住几只、多少钱、能不能领养。都是纯计算，方便写测试。
enum AquariumRules {
    static let maxLevel = 3
    /// 每一级住得下几只：小鱼缸 3 只、中鱼缸 5 只、大鱼缸 8 只
    static let capacities = [3, 5, 8]
    /// 买鱼缸、升到 2 级、升到 3 级要多少小鱼干
    static let prices = [150, 220, 320]

    /// 级数夹在 1...3 之间（存档被改坏了也不会出错）
    static func clampLevel(_ level: Int) -> Int { min(max(level, 1), maxLevel) }

    static func capacity(level: Int) -> Int { capacities[clampLevel(level) - 1] }

    /// 下一步要花多少：level 是 nil 表示还没买；满级了返回 nil
    static func nextPrice(level: Int?) -> Int? {
        guard let level else { return prices[0] }
        let lv = clampLevel(level)
        return lv < maxLevel ? prices[lv] : nil
    }

    /// 为什么现在不能领养
    enum AdoptBlock: Equatable {
        case noTank                 // 还没有鱼缸
        case needsLevel(Int)        // 鱼缸太小，要升到几级
        case full                   // 鱼缸满了
        case onlyOne                // 这种只能养一只
    }

    /// 能领养就返回 nil，不能就说为什么
    static func adoptBlock(_ species: AquaSpecies, state: AquariumState?) -> AdoptBlock? {
        guard let state else { return .noTank }
        let lv = clampLevel(state.level)
        if lv < species.minLevel { return .needsLevel(species.minLevel) }
        if let most = species.maxCount, state.count(of: species) >= most { return .onlyOne }
        if state.creatures.count >= capacity(level: lv) { return .full }
        return nil
    }

    /// 名字库：水里的小家伙用带点水汽的名字
    static let names = [
        "波波", "咕嘟", "啵啵", "小橙", "金金", "闪闪", "珍珠", "贝贝", "浪花", "水滴",
        "汽水", "小蓝", "糯米", "丸子", "鳍鳍", "小帆", "海盐", "椰奶", "冰糖", "海星",
        "珊瑚", "小舟", "涟漪", "泡芙", "果冻", "跳跳", "圆滚", "游游", "悠悠", "飘飘",
    ]
    static let englishNames = [
        "Bubbles", "Goldie", "Finn", "Splash", "Coral", "Pearl", "Ripple", "Sunny",
        "Wave", "Puddle", "Marble", "Pebble", "Shelly", "Squirt", "Drifty", "Blub",
        "Wiggles", "Sprinkle", "Lagoon", "Minnow", "Tide", "Kelp", "Glimmer", "Pip",
    ]

    static var localizedNames: [String] { L10n.isEnglish ? englishNames : names }

    /// 从名字库里挑一个没人用过的；都用过了就用 fallback
    static func pickName(pool: [String], used: Set<String>, fallback: String) -> String {
        pool.filter { !used.contains($0) }.randomElement() ?? fallback
    }

    /// 默认摆在哪里：想放在 preferred，但别压着别的家具（blocks 是它们左右两边的 x）。
    /// 放不下就找一个离 preferred 最近的空当；实在没有就还是放 preferred。
    static func freeSpot(preferred: Double, half: Double, lo: Double, hi: Double, blocks: [(Double, Double)]) -> Double {
        let want = min(max(preferred, lo), max(lo, hi))
        func fits(_ x: Double) -> Bool {
            guard x >= lo - 0.5, x <= hi + 0.5 else { return false }
            return !blocks.contains { x + half > $0.0 && x - half < $0.1 }
        }
        if fits(want) { return want }
        var options: [Double] = []
        for b in blocks {
            options.append(b.0 - half)
            options.append(b.1 + half)
        }
        let good = options.filter(fits)
        return good.min { abs($0 - want) < abs($1 - want) } ?? want
    }
}

/// 鱼缸里飘着的小东西（爱心、泡泡、水珠、星星），坐标是鱼缸画布上的格子
private struct AquaBit {
    enum Kind { case heart, bubble, bigBubble, drop, sparkle }
    var kind: Kind
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var age: CGFloat = 0        // 负数 = 还没出现
    var life: CGFloat
}

/// 桌面上的鱼缸：放在地上的一个玻璃缸，里面的小动物自己游来游去。
///
/// - 在小鱼干商店里买，可以升到 3 级：小鱼缸住 3 只、中鱼缸 5 只、大鱼缸 8 只（虎鲸只住得下大鱼缸）
/// - 默认放在地面中间（会避开爬架和狗窝），按住柜子或盖子可以左右拖着换位置
/// - 点水的上半截（或盖子）：撒鱼食，鱼游上来吃；点下半截的玻璃：敲一下，鱼吓得游开，又好奇地游回来
/// - 鼠标在玻璃上停着或在水里按住拖：鱼跟着手指游
/// - 右键：弹出鱼缸面板（名字、喂食、改名）
/// - 闲着的猫会走过来坐着看，偶尔伸爪子；狗有时会过来闻闻
///
/// 样子在 AquariumArt.swift，游泳的逻辑在 AquariumSim.swift，商店和存档在 AppAquarium.swift。
@MainActor
final class Aquarium: PixelMouseHandler {
    unowned let room: Playroom
    var state: AquariumState {
        didSet { stateChanged(old: oldValue) }
    }
    /// 一格像素多大（全屏小屋里会放大，见 RoomLayout.swift）
    var ps: CGFloat { room.buildingPixel }

    /// 鱼缸被拖到了新位置（AppDelegate 用来存档）
    var onMoved: (@MainActor () -> Void)?
    /// 右键鱼缸（AppDelegate 打开鱼缸面板）
    var onRightClick: (@MainActor (CGRect) -> Void)?
    /// 撒了鱼食（AppDelegate 记日记）
    var onFed: (@MainActor () -> Void)?
    /// 有猫来看鱼（AppDelegate 记日记）
    var onCatVisit: (@MainActor (CatController) -> Void)?

    init(room: Playroom, state: AquariumState) {
        self.room = room
        var s = state
        s.level = AquariumRules.clampLevel(s.level)
        self.state = s
        let spec = AquariumArt.spec(level: s.level)
        sim = AquaSim(water: AquaWater(spec: spec), plants: Self.plantXs(s.level), hideX: AquariumArt.anemoneX(level: s.level).map(Double.init))
        let size = NSSize(width: CGFloat(AquariumArt.canvas.w) * CatCanvas.pixelSize,
                          height: CGFloat(AquariumArt.canvas.h) * CatCanvas.pixelSize)
        panel = PetPanel(size: size, level: PetPanel.Layer.toys)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
        _ = sim.sync(s.creatures, splash: false, rng: &rng)
    }

    // MARK: - 给外面用的

    var level: Int { state.level }
    var capacity: Int { AquariumRules.capacity(level: state.level) }
    var isFull: Bool { level >= AquariumRules.maxLevel }
    /// 已经放到地上了（刚买的那一帧还没摆好）
    private(set) var placed = false
    var pos = CGPoint.zero                  // 底边中点（屏幕坐标）

    /// 升一级：鱼缸变大，晃一下、冒星星
    func upgrade() {
        guard !isFull else { return }
        state.level += 1
        celebrate()
        Log.debug("鱼缸升到了 \(level) 级，能住 \(capacity) 只")
    }

    /// 来了一只新朋友：从水面"扑通"掉进来
    func adopt(_ c: AquaCreature) {
        state.creatures.append(c)
        spawnSparkles(8)
        Log.debug("鱼缸里来了\(c.species.displayName)「\(c.name)」")
        room.requestFrame()
    }

    func rename(_ id: UUID, to name: String) {
        guard let i = state.creatures.firstIndex(where: { $0.id == id }) else { return }
        state.creatures[i].name = name
        if let s = sim.swimmer(id) { spawnHeart(at: s.x, s.y + s.half.h) }
        room.requestFrame()
    }

    /// 面板上的"喂食"：在水面两三个地方撒鱼食
    func feed() {
        let s = spec
        for k in [0.3, 0.7] {
            let x = Double(s.innerLeft) + Double(s.innerRight - s.innerLeft) * k
            sim.sprinkle(x: x, count: 4, rng: &rng)
        }
        onFed?()
        room.requestFrame()
    }

    /// 刚买 / 刚升级：晃一下，盖子上冒星星
    func celebrate() {
        wobbleUntil = CACurrentMediaTime() + 0.6
        spawnSparkles(14)
        room.requestFrame()
    }

    /// 切换房间主题后重画
    func invalidateArt() {
        art = nil
        needsDraw = true
    }

    /// 鱼缸在屏幕上占的范围（面板弹在它上面）
    var frame: CGRect {
        let top = CGFloat(spec.topRow - AquariumArt.foot + 1) * ps
        return CGRect(x: pos.x - halfWidth, y: pos.y, width: halfWidth * 2, height: top)
    }

    /// 鱼缸一半宽（含柜子），pt
    var halfWidth: CGFloat { CGFloat(spec.half + 1) * ps }

    var isDragged: Bool { dragging }
    var isMoving: Bool { dragging || sliding }

    /// 猫会好奇的地方（见 Attraction.swift）：有动物的鱼缸才有意思
    func attractions() -> [Attraction] {
        guard placed, !room.hidden, !room.isTucked(.aquarium), !state.creatures.isEmpty, !isMoving else { return [] }
        let w = 5 + Double(min(state.creatures.count, 6))
        return [Attraction(id: "aquarium", x: pos.x, kind: .watch, weight: w,
                           onVisit: { [weak self] cat in self?.catVisited(cat) })]
    }

    /// 需要的帧率：拖动 / 滑动 60；吃东西、被吓、虎鲸在跳 24；有动物在游 12；空鱼缸只冒泡泡 4
    var wantsFPS: Double {
        guard placed else { return 0 }
        if isMoving { return 60 }
        let now = CACurrentMediaTime()
        let flying = bits.contains { $0.kind != .bubble && $0.kind != .bigBubble }
        if now < wobbleUntil || sim.isBusy || flying { return 24 }
        if !sim.swimmers.isEmpty || sim.finger != nil { return 12 }
        return 4
    }

    // MARK: - 里面的东西

    private let panel: PetPanel
    private let view: PixelView
    private var sim: AquaSim
    private var rng = SystemRandomNumberGenerator()
    private var bits: [AquaBit] = []
    private var velY: CGFloat = 0
    private var sliding = false
    private var ground = Floor(y: 0, minX: 0, maxX: 0)
    private var wobbleUntil: CFTimeInterval = 0
    private var nextBubblerAt: CFTimeInterval = 0
    private var nextHeartAt: CFTimeInterval = CACurrentMediaTime() + 20
    private var lastDraw: CFTimeInterval = 0
    private var needsDraw = true

    private var isPressing = false
    private var pressPoint = CGPoint.zero
    private var pressRegion = Region.frame
    private var dragging = false
    private var fingering = false           // 在水里按住拖：鱼跟着手指
    private var grabDX: CGFloat = 0

    // 狗过来闻闻
    private weak var sniffer: Dog?
    private var sniffX: CGFloat = 0
    private var sniffNoticed = false
    private var sniffUntil: CFTimeInterval = 0
    private var nextDogCheckAt: CFTimeInterval = CACurrentMediaTime() + 40

    private var spec: AquariumArt.Spec { AquariumArt.spec(level: state.level) }

    /// 水草的 x（取每根水草两格中间）
    private static func plantXs(_ level: Int) -> [Double] {
        AquariumArt.plants(level: level).map { Double($0.x) + 1 }
    }

    private func stateChanged(old: AquariumState) {
        if state.level != old.level {
            let lv = state.level
            sim.resize(water: AquaWater(spec: AquariumArt.spec(level: lv)), plants: Self.plantXs(lv),
                       hideX: AquariumArt.anemoneX(level: lv).map(Double.init))
            invalidateArt()
        }
        let oldIDs: [UUID] = old.creatures.map(\.id)
        let newIDs: [UUID] = state.creatures.map(\.id)
        if oldIDs != newIDs {
            handle(sim.sync(state.creatures, splash: placed, rng: &rng))
        }
    }

    // MARK: - 位置

    /// 能放的范围
    private func range(_ g: Floor) -> (lo: CGFloat, hi: CGFloat) {
        let lo = g.minX + halfWidth
        return (lo, max(lo, g.maxX - halfWidth))
    }

    private func middle(_ g: Floor) -> CGFloat { (g.minX + g.maxX) / 2 }

    /// 想待在哪：拖过就按你拖的位置；没拖过就放中间，挡着爬架或狗窝就往旁边让
    private func wantX(_ g: Floor) -> CGFloat {
        let r = range(g)
        let mid = middle(g)
        if let off = state.offsetX { return clamp(mid + CGFloat(off), r.lo, r.hi) }
        var blocks: [(Double, Double)] = []
        if room.tree.exists { blocks.append((Double(room.tree.leftEdge), Double(room.tree.rightEdge))) }
        if let h = room.openDogHouse {
            let f = h.frame
            blocks.append((Double(f.minX), Double(f.maxX)))
        }
        let x = AquariumRules.freeSpot(preferred: Double(mid), half: Double(halfWidth + 4 * ps),
                                       lo: Double(r.lo), hi: Double(r.hi), blocks: blocks)
        return clamp(CGFloat(x), r.lo, r.hi)
    }

    /// 画布左下角在屏幕上的位置
    private var origin: CGPoint {
        CGPoint(x: pos.x - CGFloat(AquariumArt.cx) * ps, y: pos.y - CGFloat(AquariumArt.foot) * ps)
    }

    /// 屏幕上的一个点在鱼缸画布上是第几格
    private func cell(_ p: CGPoint) -> (x: Double, y: Double) {
        let o = origin
        return (Double((p.x - o.x) / ps), Double((p.y - o.y) / ps))
    }

    /// 一键整理：把鱼缸中心摆到 x
    func place(centerX x: CGFloat, ground: Floor) {
        state.offsetX = Double(x - middle(ground))
    }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat, ground g: Floor) {
        ground = g
        let want = wantX(g)
        if !placed {
            pos = CGPoint(x: want, y: g.y)
            placed = true
        }
        var dx: CGFloat = 0
        if !dragging {
            dx = want - pos.x
            let slide = 300 * dt
            pos.x = abs(dx) <= slide ? want : pos.x + (dx > 0 ? slide : -slide)
        }
        if pos.y > g.y + 0.5 {                      // 地面变低（进了全屏）：掉下去
            velY -= Physics.gravity * dt
            pos.y = max(g.y, pos.y + velY * dt)
            if pos.y == g.y { velY = 0 }
        } else {
            pos.y = g.y
            velY = 0
        }
        sliding = abs(dx) > 0.5 || velY != 0

        updateHoverFinger()
        handle(sim.step(dt: Double(dt), rng: &rng))
        // 冒泡石：一串一串的小泡泡
        if now >= nextBubblerAt && !room.hidden {
            nextBubblerAt = now + Double.random(in: 0.5...1.1)
            let bx = CGFloat(AquariumArt.bubblerX(level: level))
            spawnBubble(x: bx + CGFloat.random(in: -0.5...0.5), y: CGFloat(spec.gravelTop + 3), big: Int.random(in: 0..<4) == 0)
        }
        stepBits(dt)
        checkDogs(now)
        // 偶尔有一只冒个小爱心（猫在看的时候冒得勤一点）
        if now >= nextHeartAt {
            let watching = sim.catWatching
            nextHeartAt = now + (watching ? Double.random(in: 2...4) : Double.random(in: 25...60))
            let fans = sim.swimmers.filter { !watching || $0.mode == .crowd }
            if !room.hidden, let s = fans.randomElement() { spawnHeart(at: s.x, s.y + s.half.h) }
        }
    }

    /// 鼠标停在玻璃上（没按着）：鱼跟着它游
    private func updateHoverFinger() {
        if fingering { return }
        guard placed, !room.hidden, !dragging else {
            sim.finger = nil
            return
        }
        let c = cell(NSEvent.mouseLocation)
        sim.finger = inWater(c) ? c : nil
    }

    private func inWater(_ c: (x: Double, y: Double)) -> Bool {
        let s = spec
        return c.x > Double(s.innerLeft) && c.x < Double(s.innerRight + 1)
            && c.y > Double(s.gravelTop + 1) && c.y < Double(s.surface)
    }

    /// 模拟里发生的事 → 冒爱心、泡泡、水花
    private func handle(_ events: [AquaEvent]) {
        for e in events {
            switch e {
            case .ate(let id):
                if let i = state.creatures.firstIndex(where: { $0.id == id }) {
                    state.creatures[i].meals = (state.creatures[i].meals ?? 0) + 1
                }
            case .heart(let x, let y):
                spawnHeart(at: x, y)
            case .bubble(let x, let y):
                spawnBubble(x: CGFloat(x), y: CGFloat(y), big: Bool.random())
            case .splash(let x):
                splash(at: CGFloat(x))
            case .spout(let x, let y):
                spout(at: CGFloat(x), CGFloat(y))
            }
        }
    }

    private func stepBits(_ dt: CGFloat) {
        guard !bits.isEmpty else { return }
        let surface = CGFloat(spec.surface)
        for i in bits.indices {
            bits[i].age += dt
            guard bits[i].age > 0 else { continue }
            switch bits[i].kind {
            case .drop:
                bits[i].vy -= 40 * dt
            case .bubble, .bigBubble:
                bits[i].x += sin(bits[i].age * 7 + bits[i].y) * 0.08
            default:
                break
            }
            bits[i].x += bits[i].vx * dt
            bits[i].y += bits[i].vy * dt
        }
        bits.removeAll { b in
            if b.age >= b.life { return true }
            switch b.kind {
            case .bubble, .bigBubble: return b.y >= surface - 0.5
            case .drop: return b.vy < 0 && b.y < surface
            default: return false
            }
        }
    }

    private func spawnBubble(x: CGFloat, y: CGFloat, big: Bool) {
        guard bits.count < 60 else { return }
        bits.append(AquaBit(kind: big ? .bigBubble : .bubble, x: x, y: y, vx: 0, vy: CGFloat.random(in: 4...6.5), life: 8))
    }

    private func spawnHeart(at x: Double, _ y: Double) {
        let b = AquaBit(kind: .heart, x: CGFloat(x) - 3, y: CGFloat(y), vx: CGFloat.random(in: -1...1), vy: 5, life: 1.3)
        bits.append(b)
    }

    private func splash(at x: CGFloat) {
        let y = CGFloat(spec.surface) + 0.5
        for i in 0..<8 {
            let side: CGFloat = i % 2 == 0 ? -1 : 1
            let b = AquaBit(kind: .drop, x: x + side * CGFloat.random(in: 0...3), y: y,
                            vx: side * CGFloat.random(in: 2...6), vy: CGFloat.random(in: 7...12),
                            age: -CGFloat(i) * 0.02, life: 1.5)
            bits.append(b)
        }
    }

    private func spout(at x: CGFloat, _ y: CGFloat) {
        for i in 0..<9 {
            let b = AquaBit(kind: .drop, x: x + CGFloat.random(in: -0.6...0.6), y: y,
                            vx: CGFloat.random(in: -1.5...1.5), vy: CGFloat.random(in: 9...13),
                            age: -CGFloat(i) * 0.05, life: 1.6)
            bits.append(b)
        }
    }

    private func spawnSparkles(_ n: Int) {
        let s = spec
        for _ in 0..<n {
            let b = AquaBit(kind: .sparkle, x: CGFloat.random(in: CGFloat(s.left)...CGFloat(s.right)),
                            y: CGFloat(s.lidTop) + CGFloat.random(in: -4...4),
                            vx: CGFloat.random(in: -4...4), vy: CGFloat.random(in: 3...9),
                            age: -CGFloat.random(in: 0...0.4), life: 1.1)
            bits.append(b)
        }
    }

    // MARK: - 猫和狗

    /// 猫走到鱼缸前面坐下了：好奇的鱼凑过来，胆小的躲起来
    private func catVisited(_ cat: CatController) {
        let c = cell(cat.pos)
        sim.visit(x: c.x, duration: 9)
        nextHeartAt = CACurrentMediaTime() + 1.5
        onCatVisit?(cat)
        Log.debug("\(cat.name) 来看鱼了")
        room.requestFrame()
    }

    /// 狗有时会走过来闻闻鱼缸（只用 Dog 公开的方法）
    private func checkDogs(_ now: CFTimeInterval) {
        if let d = sniffer {
            if !sniffNoticed && d.act == .sniff && abs(d.pos.x - sniffX) < 12 {
                sniffNoticed = true
                sim.visit(x: cell(d.pos).x, duration: 4)
            }
            if now > sniffUntil { sniffer = nil }
            return
        }
        guard now >= nextDogCheckAt else { return }
        nextDogCheckAt = now + Double.random(in: 45...100)
        guard placed, !room.hidden, !room.isTucked(.aquarium), !state.creatures.isEmpty, Double.random(in: 0..<1) < 0.4,
              let dog = room.dogs.filter({ $0.isAvailableForSocial }).randomElement() else { return }
        let side: CGFloat = dog.pos.x < pos.x ? -1 : 1
        let x = pos.x + side * (halfWidth + 14)
        guard x > ground.minX + 10, x < ground.maxX - 10 else { return }
        dog.walkToSocial(x: x, then: .sniff, faceLeft: side > 0, duration: 3.5, now: now)
        sniffer = dog
        sniffX = x
        sniffNoticed = false
        sniffUntil = now + 20
        Log.debug("\(dog.name) 过去闻闻鱼缸")
    }

    // MARK: - 画

    /// 画好的图（换主题 / 升级时清掉重画）
    private struct Art {
        let level: Int
        let palette: Palette
        let base: CGImage
        let plants: [CGImage]
        let front: CGImage
        let shine: CGImage
        let surface: [CGImage]
        let mask: PixelGrid
        var sprites: [AquaSpriteKey: CGImage] = [:]
        let flakes: [CGImage]
        let bubble: CGImage
        let bigBubble: CGImage
        let drop: CGImage
    }
    private var art: Art?

    private func ensureArt() -> Art {
        if let a = art, a.level == level { return a }
        let lv = level
        let pal = AquariumArt.palette(base: room.art.palette)
        let base = AquariumArt.drawTank(level: lv)
        let plants: [CGImage] = (0..<2).map { AquariumArt.drawPlants(level: lv, frame: $0).makeImage(palette: pal) }
        let surface: [CGImage] = (0..<3).map { AquariumArt.drawSurface(level: lv, frame: $0).makeImage(palette: pal) }
        let flakes: [CGImage] = (0..<6).map { AquariumArt.flake($0).makeImage(palette: pal) }
        let a = Art(level: lv, palette: pal, base: base.makeImage(palette: pal), plants: plants,
                    front: AquariumArt.drawFront(level: lv).makeImage(palette: pal),
                    shine: AquariumArt.drawShine(level: lv).makeImage(palette: pal),
                    surface: surface, mask: base, flakes: flakes,
                    bubble: AquariumArt.bubble(big: false).makeImage(palette: pal),
                    bigBubble: AquariumArt.bubble(big: true).makeImage(palette: pal),
                    drop: AquariumArt.drop().makeImage(palette: pal))
        art = a
        return a
    }

    private func sprite(_ key: AquaSpriteKey) -> CGImage {
        if let img = art?.sprites[key] { return img }
        let pal = art?.palette ?? AquariumArt.palette(base: room.art.palette)
        let img = AquariumArt.creature(key).makeImage(palette: pal)
        if (art?.sprites.count ?? 0) > 160 { art?.sprites.removeAll() }
        art?.sprites[key] = img
        return img
    }

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden, placed else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let o = origin
        let frameOrigin = NSPoint(x: o.x.rounded(), y: o.y.rounded())
        panel.fit(view, cells: AquariumArt.canvas, pixel: ps)
        if panel.frame.origin != frameOrigin { panel.setFrameOrigin(frameOrigin) }
        if !panel.isVisible {
            panel.orderFrontRegardless()
            needsDraw = true
        }
        // 只按自己要的帧率重画（猫跑得快时主循环是 60 帧，鱼缸不用跟着画 60 次）
        let interval = 1 / max(wantsFPS, 4)
        if needsDraw || now - lastDraw >= interval * 0.85 {
            needsDraw = false
            lastDraw = now
            draw(now)
        }
        panel.updatePassThrough(force: isPressing, pixel: ps) { [weak self] x, y in self?.isSolid(x, y) ?? false }
    }

    private func draw(_ now: CFTimeInterval) {
        let a = ensureArt()
        let shift: CGFloat = now < wobbleUntil ? (Int(now * 16) % 2 == 0 ? 1 : -1) : 0
        var items: [DrawItem] = []
        items.append(DrawItem(image: a.base, x: shift, y: 0))
        items.append(DrawItem(image: a.plants[Int(now / 0.9) % 2], x: shift, y: 0))
        for f in sim.flakes {
            let img = a.flakes[f.variant % a.flakes.count]
            let fade: CGFloat = f.age > AquaSim.flakeLife - 2 ? CGFloat(max(0, (AquaSim.flakeLife - f.age) / 2)) : 1
            items.append(DrawItem(image: img, x: CGFloat(f.x.rounded(.down)) + shift, y: CGFloat(f.y.rounded(.down)), alpha: fade))
        }
        for s in sim.swimmers {
            let p = s.pose(at: sim.time)
            let key = AquaSpriteKey(species: s.species, frame: p.frame, pose: p.pose, facingLeft: s.facingLeft)
            let size = AquariumArt.spriteSize(s.species)
            let x = (s.x - Double(size.w) / 2).rounded()
            let y = (s.y - Double(size.h) / 2).rounded()
            items.append(DrawItem(image: sprite(key), x: CGFloat(x) + shift, y: CGFloat(y)))
        }
        for b in bits where b.age >= 0 && (b.kind == .bubble || b.kind == .bigBubble) {
            let img = b.kind == .bubble ? a.bubble : a.bigBubble
            items.append(DrawItem(image: img, x: b.x.rounded(.down) + shift, y: b.y.rounded(.down)))
        }
        items.append(DrawItem(image: a.front, x: shift, y: 0))
        items.append(DrawItem(image: a.surface[Int(now / 0.4) % 3], x: shift, y: 0))
        items.append(DrawItem(image: a.shine, x: shift, y: 0, alpha: 0.55))
        for b in bits where b.age >= 0 && b.kind != .bubble && b.kind != .bigBubble {
            let fade: CGFloat = max(0, 1 - pow(b.age / b.life, 3))
            let img: CGImage
            switch b.kind {
            case .drop: img = a.drop
            case .heart: img = room.art.particle(.heart)
            default: img = room.art.particle(.sparkle)
            }
            items.append(DrawItem(image: img, x: b.x.rounded(.down) + shift, y: b.y.rounded(.down), alpha: fade))
        }
        view.items = items
        view.needsDisplay = true
    }

    private func isSolid(_ x: Int, _ y: Int) -> Bool {
        guard let m = art?.mask else { return false }
        return m[x, y] != .clear
    }

    // MARK: - 鼠标

    /// 点在鱼缸哪一块：
    /// - 盖子（lid）、柜子和两边玻璃（frame）：按住拖 = 挪鱼缸；点盖子撒鱼食，点柜子敲一下
    /// - 水的上半截（upper）：点一下撒鱼食；下半截（lower）：点一下敲玻璃。在水里按住拖 = 手指
    private enum Region { case frame, lid, upper, lower }

    private func region(_ c: (x: Double, y: Double)) -> Region {
        let s = spec
        let gx = Int(c.x.rounded(.down)), gy = Int(c.y.rounded(.down))
        if gy >= s.glassTop { return .lid }
        if gy <= s.glassBottom || gx <= s.left || gx >= s.right { return .frame }
        return gy >= (s.gravelTop + s.surface) / 2 ? .upper : .lower
    }

    func pixelMouseDown(_ v: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
        grabDX = p.x - pos.x
        dragging = false
        fingering = false
        pressRegion = region(cell(p))
    }

    /// 按住拖：在水里拖 = 手指在玻璃上划，鱼跟着；按住柜子 / 盖子拖 = 整个鱼缸左右挪
    func pixelMouseDragged(_ v: PixelView, to p: CGPoint) {
        guard isPressing else { return }
        if !dragging && !fingering {
            guard abs(p.x - pressPoint.x) > 6 || abs(p.y - pressPoint.y) > 6 else { return }
            let inWater = pressRegion == .upper || pressRegion == .lower
            if inWater { fingering = true } else { dragging = true }
        }
        if fingering {
            let c = cell(p)
            let s = spec
            let x = min(max(c.x, Double(s.innerLeft)), Double(s.innerRight))
            let y = min(max(c.y, Double(s.gravelTop + 2)), Double(s.surface - 1))
            sim.finger = (x, y)
        } else {
            let r = range(ground)
            pos.x = clamp(p.x - grabDX, r.lo, r.hi)
            state.offsetX = Double(pos.x - middle(ground))
        }
        room.requestFrame()
    }

    func pixelMouseUp(_ v: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        if dragging {
            dragging = false
            Log.debug("鱼缸挪到了新位置")
            onMoved?()
            room.requestFrame()
            return
        }
        if fingering {
            fingering = false
            sim.finger = nil
            return
        }
        guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 6 else { return }
        clicked(at: cell(p))
    }

    func pixelRightMouseDown(_ v: PixelView, with event: NSEvent) {
        onRightClick?(frame)
    }

    /// 点一下：上半截和盖子撒鱼食，下半截和柜子敲玻璃
    private func clicked(at c: (x: Double, y: Double)) {
        let s = spec
        switch region(c) {
        case .lid, .upper:
            let x = min(max(c.x, Double(s.innerLeft + 2)), Double(s.innerRight - 2))
            sim.sprinkle(x: x, count: 5, rng: &rng)
            onFed?()
        case .lower, .frame:
            let x = min(max(c.x, Double(s.innerLeft + 1)), Double(s.innerRight - 1))
            let y = min(max(c.y, Double(s.gravelTop + 2)), Double(s.surface - 2))
            sim.tap(x: x, y: y)
            wobbleUntil = CACurrentMediaTime() + 0.2
            spawnBubble(x: CGFloat(x), y: CGFloat(y), big: true)
        }
        room.requestFrame()
    }
}
