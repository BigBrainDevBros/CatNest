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

/// 家里最多养几只：猫不限数量；狗最多 4 只（狗要遛，多了照顾不过来）
enum Household {
    static let maxDogs = 4
}

/// 一只狗的存档记录（所有新增字段均可选，向后兼容旧存档）
struct DogRecord: Codable {
    var id = UUID()
    var name: String
    var look: DogLook
    var walkNeed = 0.8              // 想出门的程度（0...1）。刚领养回来就很想出去玩
    var mood = 0.7                  // 心情（0...1）
    var bond = 0.0                  // 亲密度（0...100）
    var walks = 0                   // 一共散了几次步
    var adoptedAt = Date()
    var lastWalkAt: Date?
    var needs: DogNeeds?
    var traits: [DogTrait]?
    var tricks: [DogTrick]?
    var affinities: [String: Double]?
    var treatsFed: Int?
    var brushes: Int?

    init(id: UUID = UUID(), name: String, look: DogLook, walkNeed: Double = 0.8, mood: Double = 0.7,
         bond: Double = 0.0, walks: Int = 0, adoptedAt: Date = Date(), lastWalkAt: Date? = nil,
         needs: DogNeeds? = nil, traits: [DogTrait]? = nil, tricks: [DogTrick]? = nil,
         affinities: [String: Double]? = nil, treatsFed: Int? = nil, brushes: Int? = nil) {
        self.id = id
        self.name = name
        self.look = look
        self.walkNeed = walkNeed
        self.mood = mood
        self.bond = bond
        self.walks = walks
        self.adoptedAt = adoptedAt
        self.lastWalkAt = lastWalkAt
        self.needs = needs ?? DogNeeds(walkNeed: walkNeed)
        self.traits = traits ?? DogTrait.randomPair()
        self.tricks = tricks ?? [.sit]
        self.affinities = affinities ?? [:]
        self.treatsFed = treatsFed ?? 0
        self.brushes = brushes ?? 0
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        look = try c.decode(DogLook.self, forKey: .look)
        walkNeed = try c.decodeIfPresent(Double.self, forKey: .walkNeed) ?? 0.8
        mood = try c.decodeIfPresent(Double.self, forKey: .mood) ?? 0.7
        bond = try c.decodeIfPresent(Double.self, forKey: .bond) ?? 0.0
        walks = try c.decodeIfPresent(Int.self, forKey: .walks) ?? 0
        adoptedAt = try c.decodeIfPresent(Date.self, forKey: .adoptedAt) ?? Date()
        lastWalkAt = try c.decodeIfPresent(Date.self, forKey: .lastWalkAt)
        needs = try c.decodeIfPresent(DogNeeds.self, forKey: .needs) ?? DogNeeds(walkNeed: walkNeed)
        traits = try c.decodeIfPresent([DogTrait].self, forKey: .traits)
        tricks = try c.decodeIfPresent([DogTrick].self, forKey: .tricks)
        affinities = try c.decodeIfPresent([String: Double].self, forKey: .affinities)
        treatsFed = try c.decodeIfPresent(Int.self, forKey: .treatsFed)
        brushes = try c.decodeIfPresent(Int.self, forKey: .brushes)
    }
}

/// 桌面上的一只小狗：拥有独立需求、性格、情绪、技能和社交关系。
@MainActor
final class Dog: PixelMouseHandler {
    /// 现在在干什么
    enum Act: Hashable {
        case stand, walk, run, sit, lie, sleep, sniff, hop, bark, leash
        case playBow, bellyUp, headTilt, stretch, spin, dig, trickPaw, cuddle
    }

    let id: UUID
    var name: String
    let book: DogArtBook
    unowned let room: Playroom
    let ps = CatCanvas.pixelSize

    var needs: DogNeeds
    var walkNeed: Double {
        get { needs.walkNeed }
        set { needs.walkNeed = newValue }
    }
    var mood: Double
    var bond: Double
    var traits: Set<DogTrait>
    var learnedTricks: Set<DogTrick>
    var affinities: [String: Double]
    var emotion: Emotion = .content
    var isVisitor = false               // 送给别人后回来看你的狗：不进存档的 dogs（见 AppGiveaway.swift）
    var debugFast = false

    /// 出去散步了：桌面上的这只先藏起来
    var isOut = false {
        didSet { if isOut { particles.removeAll() } }
    }
    var onClick: (@MainActor (Dog) -> Void)?
    var onRightClick: (@MainActor (Dog) -> Void)?

    var pos = CGPoint.zero              // 脚底中心，全局屏幕坐标（pt）
    private(set) var facingLeft = false
    private var placed = false
    private(set) var act: Act = .stand
    private var actStart: CFTimeInterval = 0
    private var actUntil: CFTimeInterval = 0
    private var targetX: CGFloat?
    private var afterArrive: Act = .stand
    private var afterArriveDuration: Double?
    private var afterArriveFaceLeft: Bool?
    private var particles: [Particle] = []
    private var nextZzzAt: CFTimeInterval = 0
    private var lastPetAt: CFTimeInterval = -100
    private var recentActs: [Act] = []

    private let panel: PetPanel
    private let view: PixelView
    private var box: GridBox?
    private var shownSignature = ""
    private var isPressing = false
    private var pressPoint = CGPoint.zero

    /// 窗口比狗高 10 格，给头上冒的爱心、Zzz 留地方
    private static let headroom = 10

    /// 想出门了（叼着绳子等你）
    var wantsWalk: Bool { needs.wantsWalk }

    /// 当前是否空闲、可以参与多宠社交互动
    var isAvailableForSocial: Bool {
        guard placed, !isOut else { return false }
        switch act {
        case .stand, .sit, .lie, .walk, .sniff: return true
        default: return false
        }
    }

    init(record r: DogRecord, room: Playroom) {
        id = r.id
        name = r.name
        book = DogArtBook(look: r.look, base: room.art.palette)
        self.room = room
        needs = r.needs ?? DogNeeds(walkNeed: r.walkNeed)
        mood = r.mood
        bond = r.bond
        traits = Set((r.traits ?? []).isEmpty ? DogTrait.randomPair() : (r.traits ?? []))
        learnedTricks = Set((r.tricks ?? []).isEmpty ? [.sit] : (r.tricks ?? []))
        affinities = r.affinities ?? [:]
        let size = NSSize(width: CGFloat(DogArtist.width) * CatCanvas.pixelSize,
                          height: CGFloat(DogArtist.height + Self.headroom) * CatCanvas.pixelSize)
        panel = PetPanel(size: size, level: PetPanel.Layer.cat)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
    }

    var look: DogLook { book.look }

    /// 狗在屏幕上实际占的范围（面板弹在它上面）
    var spriteFrame: CGRect {
        guard let b = box else { return panel.frame }
        let f = panel.frame
        return CGRect(x: f.minX + CGFloat(b.minX) * ps, y: f.minY + CGFloat(b.minY) * ps,
                      width: CGFloat(b.width) * ps, height: CGFloat(b.height) * ps)
    }

    /// 需要的帧率：跑跳/互动 30，坐着站着 8，趴着睡觉 3
    func desiredFPS(hidden: Bool) -> Double {
        if hidden || isOut { return 0 }
        if !particles.isEmpty || isPressing { return 30 }
        switch act {
        case .walk, .run, .hop, .bark, .playBow, .spin, .dig, .trickPaw: return 30
        case .stand, .sit, .sniff, .leash, .headTilt, .stretch, .bellyUp: return 8
        case .lie, .sleep, .cuddle: return 3
        }
    }

    // MARK: - Affinity Helpers

    func affinity(with otherID: UUID) -> Double {
        affinities[otherID.uuidString] ?? 0.0
    }

    func adjustAffinity(with otherID: UUID, by delta: Double) {
        let key = otherID.uuidString
        affinities[key] = clamp((affinities[key] ?? 0.0) + delta, -1.0, 1.0)
    }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat, floor: Floor) {
        if !isOut {
            let pace: DogNeeds.Pace
            switch act {
            case .sleep, .cuddle: pace = .sleeping
            case .walk, .run, .hop, .playBow, .spin, .dig: pace = .active
            default: pace = .idle
            }
            needs.tick(dt: Double(dt), pace: pace, traits: traits, debugFast: debugFast)
        }
        let moodFloor = (needs.isHungry || needs.wantsPlay) ? 0.35 : 0.55
        if mood > moodFloor {
            mood = max(moodFloor, mood - Double(dt) / 2400)
        }
        updateParticles(dt: dt)
        if isOut { return }

        let half = 9 * ps
        var lo = floor.minX + half, hi = floor.maxX - half
        if hi < lo { (lo, hi) = ((lo + hi) / 2, (lo + hi) / 2) }
        if !placed {
            pos = CGPoint(x: .random(in: lo...hi), y: floor.y)
            placed = true
            set(.sit, now, 2)
        }
        pos.y = floor.y
        if pos.x < lo || pos.x > hi { pos.x = min(max(pos.x, lo), hi) }

        switch act {
        case .walk, .run:
            guard let tx = targetX.map({ min(max($0, lo), hi) }) else { decide(now, lo: lo, hi: hi); break }
            let dx = tx - pos.x
            let speed = (act == .run ? 30 : 12) * ps
            if abs(dx) <= speed * dt {
                pos.x = tx
                targetX = nil
                arrive(now)
            } else {
                pos.x += dx > 0 ? speed * dt : -speed * dt
                facingLeft = dx < 0
            }
        case .sleep, .cuddle:
            emitZzz(now)
            if now >= actUntil {
                // Smooth transition: stretch gently after waking up
                if Double.random(in: 0..<1) < 0.7 {
                    set(.stretch, now, 2.4)
                } else {
                    decide(now, lo: lo, hi: hi)
                }
            }
        default:
            if now >= actUntil { decide(now, lo: lo, hi: hi) }
        }
    }

    private func set(_ a: Act, _ now: CFTimeInterval, _ duration: Double) {
        act = a
        actStart = now
        actUntil = now + duration
    }

    /// 走到目的地了
    private func arrive(_ now: CFTimeInterval) {
        let next = afterArrive
        let customDur = afterArriveDuration
        let customFace = afterArriveFaceLeft
        afterArrive = .stand
        afterArriveDuration = nil
        afterArriveFaceLeft = nil
        if let f = customFace { facingLeft = f }
        switch next {
        case .sniff: set(.sniff, now, customDur ?? .random(in: 2...3.5))
        case .hop: set(.hop, now, customDur ?? 0.9)
        case .playBow: set(.playBow, now, customDur ?? 2.2)
        case .cuddle: set(.cuddle, now, customDur ?? .random(in: 10...18))
        case .bellyUp: set(.bellyUp, now, customDur ?? 3.2)
        case .headTilt: set(.headTilt, now, customDur ?? 2.2)
        default: set(.stand, now, customDur ?? .random(in: 1...2.5))
        }
    }

    /// 外部社交引擎触发的互动动作
    func performSocial(_ action: Act, faceLeft: Bool, duration: Double, now: CFTimeInterval, hearts: Int = 0, sparkles: Int = 0) {
        targetX = nil
        facingLeft = faceLeft
        set(action, now, duration)
        if hearts > 0 { spawnHearts(hearts) }
        if sparkles > 0 { spawnSparkles(sparkles) }
        mood = min(1.0, mood + 0.05)
        needs.playSession(amount: 0.12)
        room.requestFrame()
    }

    func walkToSocial(x: CGFloat, then action: Act, faceLeft: Bool, duration: Double, now: CFTimeInterval, run: Bool = false) {
        targetX = x
        afterArrive = action
        afterArriveDuration = duration
        afterArriveFaceLeft = faceLeft
        set(run ? .run : .walk, now, 20)
        facingLeft = x < pos.x
    }

    /// 这件事做完了，结合情绪、性格与需求挑下一件
    private func decide(_ now: CFTimeInterval, lo: CGFloat, hi: CGFloat) {
        let hour = Calendar.current.component(.hour, from: Date())
        let eval = DogEmotionEngine.evaluate(needs: needs, mood: mood, traits: traits, hour: hour)
        emotion = eval.emotion
        let bias = eval.bias
        let isCalm = room.loop?.calmMode == true

        let m = NSEvent.mouseLocation
        let mouseNear = abs(m.x - pos.x) < 100 && m.y > pos.y - 20 && m.y < pos.y + 130

        // Calm mode keeps dogs peaceful and non-disruptive during focus/presentations
        if isCalm {
            let calmChoices: [(Double, Act)] = [(35, .lie), (30, .sleep), (25, .cuddle), (10, .sit)]
            let picked = pickWeighted(calmChoices)
            set(picked, now, picked == .sleep || picked == .cuddle ? .random(in: 18...35) : .random(in: 6...12))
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

        // 鼠标就在旁边：好奇歪头或坐下摇尾巴
        if mouseNear && Double.random(in: 0..<1) < (traits.contains(.loyal) ? 0.6 : 0.4) {
            facingLeft = m.x < pos.x
            if traits.contains(.curious) || traits.contains(.goofy) {
                set(.headTilt, now, .random(in: 2.2...3.5))
            } else {
                set(.sit, now, .random(in: 3...5))
            }
            return
        }

        var options: [(Double, Act)] = [
            (24 * bias.play, .walk),
            (15, .sit),
            (12 * bias.rest, .lie),
            (10 * bias.rest * (needs.isTired ? 2.6 : 1.0), .sleep),
            (9 * bias.curiosity, .sniff),
            (7 * bias.rest, .stretch),
            (8 * bias.curiosity, .headTilt),
            (9 * bias.play, .playBow),
            (7 * bias.play * (traits.contains(.goofy) || traits.contains(.cuddly) ? 1.7 : 1.0), .bellyUp),
            (6 * bias.curiosity * (traits.contains(.curious) || traits.contains(.energetic) ? 1.6 : 1.0), .dig),
            (6 * bias.play * (needs.isHyper ? 1.8 : 1.0), .run),
            (5 * bias.trick * (learnedTricks.contains(.spin) ? 1.5 : 0.4), .spin),
            (4 * bias.trick * (learnedTricks.contains(.paw) ? 1.6 : 0.2), .trickPaw),
            (5 * bias.rest * (traits.contains(.cuddly) || traits.contains(.gentle) ? 1.6 : 1.0), .cuddle),
        ]

        // Anti-repetition decay
        options = options.map { (w, a) in
            (recentActs.contains(a) ? w * 0.28 : w, a)
        }
        let chosen = pickWeighted(options)
        recentActs.append(chosen)
        if recentActs.count > 3 { recentActs.removeFirst() }

        switch chosen {
        case .walk:
            walk(to: .random(in: lo...hi), then: .stand, now)
        case .run:
            walk(to: .random(in: lo...hi), then: Bool.random() ? .playBow : .hop, now, run: true)
        case .sit:
            set(.sit, now, .random(in: 4...8))
        case .lie:
            set(.lie, now, .random(in: 6...12))
        case .sleep:
            set(.sleep, now, .random(in: 18...40))
        case .cuddle:
            set(.cuddle, now, .random(in: 14...28))
        case .sniff:
            set(.sniff, now, .random(in: 2.2...3.5))
        case .stretch:
            set(.stretch, now, 2.5)
        case .headTilt:
            set(.headTilt, now, 2.4)
        case .playBow:
            set(.playBow, now, 2.2)
            spawnSparkles(1)
        case .bellyUp:
            set(.bellyUp, now, 3.6)
        case .dig:
            set(.dig, now, 2.6)
            spawnSparkles(1)
        case .spin:
            set(.spin, now, 1.8)
            spawnSparkles(2)
        case .trickPaw:
            set(.trickPaw, now, 2.4)
            spawnHearts(1)
        default:
            set(.stand, now, 2.0)
        }
    }

    private func pickWeighted(_ options: [(Double, Act)]) -> Act {
        let total = options.reduce(0.0) { $0 + max(0, $1.0) }
        var r = Double.random(in: 0..<max(total, 0.0001))
        for (w, a) in options {
            r -= max(0, w)
            if r < 0 { return a }
        }
        return options.last?.1 ?? .stand
    }

    private func walk(to x: CGFloat, then next: Act, _ now: CFTimeInterval, run: Bool = false) {
        targetX = x
        afterArrive = next
        afterArriveDuration = nil
        afterArriveFaceLeft = nil
        set(run ? .run : .walk, now, 30)
        facingLeft = x < pos.x
    }

    // MARK: - 狗窝

    /// 狗窝被点了：住在里面的狗醒过来、钻出来（DogHouse 调用；具体动作在这里写）
    func wakeUpInHouse() {}

    // MARK: - Care Actions

    /// 被摸了：冒爱心、蹦一下或翻肚皮、心情变好；每 4 秒最多涨一次亲密度
    func pet() {
        let now = CACurrentMediaTime()
        spawnHearts(3)
        mood = min(1, mood + 0.1)
        needs.playSession(amount: 0.08)
        if now - lastPetAt > 4 { bond = min(100, bond + 1) }
        lastPetAt = now
        targetX = nil
        if traits.contains(.cuddly) || traits.contains(.goofy) {
            set(Bool.random() ? .bellyUp : .hop, now, 1.8)
        } else {
            set(.hop, now, 0.9)
        }
        room.requestFrame()
    }

    func feedTreat() {
        let now = CACurrentMediaTime()
        needs.feedTreat()
        mood = min(1.0, mood + (traits.contains(.foodie) ? 0.18 : 0.12))
        bond = min(100, bond + 1.5)
        targetX = nil
        spawnHearts(4)
        set(.hop, now, 1.2)
        room.requestFrame()
    }

    func brushCoat() {
        let now = CACurrentMediaTime()
        needs.brushCoat()
        mood = min(1.0, mood + 0.14)
        bond = min(100, bond + 1.5)
        targetX = nil
        spawnSparkles(3)
        spawnHearts(2)
        set(.sit, now, 3.0)
        room.requestFrame()
    }

    func bellyRub() {
        let now = CACurrentMediaTime()
        needs.playSession(amount: 0.35)
        mood = min(1.0, mood + 0.16)
        bond = min(100, bond + 1.5)
        targetX = nil
        spawnHearts(4)
        set(.bellyUp, now, 3.6)
        room.requestFrame()
    }

    /// Practices a trick (learning a new one if bond threshold is met) and returns the trick performed.
    @discardableResult
    func practiceTrick() -> (trick: DogTrick, newlyLearned: Bool) {
        let now = CACurrentMediaTime()
        let newlyLearned: Bool
        let trick: DogTrick
        if let next = DogEmotionEngine.nextLearnableTrick(bond: bond, learned: learnedTricks) {
            learnedTricks.insert(next)
            trick = next
            newlyLearned = true
            bond = min(100, bond + 3)
        } else {
            trick = learnedTricks.randomElement() ?? .sit
            newlyLearned = false
            bond = min(100, bond + 1)
        }
        needs.playSession(amount: 0.22)
        mood = min(1.0, mood + 0.12)
        targetX = nil
        spawnSparkles(newlyLearned ? 5 : 2)
        spawnHearts(newlyLearned ? 4 : 2)
        switch trick {
        case .sit: set(.sit, now, 2.5)
        case .paw: set(.trickPaw, now, 2.8)
        case .spin: set(.spin, now, 2.0)
        case .playBow: set(.playBow, now, 2.6)
        case .rollOver: set(.bellyUp, now, 3.2)
        }
        room.requestFrame()
        return (trick, newlyLearned)
    }

    /// 散步回来：开心地冒一串爱心，坐下
    func welcomeHome() {
        let now = CACurrentMediaTime()
        spawnHearts(4)
        targetX = nil
        set(.sit, now, 4)
    }

    // MARK: - 画

    private func spriteKey(_ now: CFTimeInterval) -> DogKey {
        let t = now - actStart
        var key = DogKey(pose: .stand, frame: 0, facingLeft: facingLeft)
        switch act {
        case .stand: key.pose = .stand; key.frame = Int(now * 2) % 2
        case .walk: key.pose = .walk; key.frame = Int(now * 8) % 4
        case .run: key.pose = .run; key.frame = Int(now * 12) % 4
        case .sit: key.pose = .sit; key.frame = Int(now * 3) % 2
        case .lie: key.pose = .lie; key.frame = Int(now) % 2
        case .sleep: key.pose = .sleep; key.frame = Int(now * 1.2) % 2
        case .sniff: key.pose = .sniff; key.frame = Int(now * 3) % 2
        case .hop: key.pose = .hop; key.frame = Int(t * 6) % 2
        case .bark: key.pose = .bark; key.frame = Int(t * 5) % 2
        case .leash: key.pose = .leash; key.frame = Int(now * 3) % 2
        case .playBow: key.pose = .playBow; key.frame = Int(t * 6) % 2
        case .bellyUp: key.pose = .bellyUp; key.frame = Int(t * 3) % 2
        case .headTilt: key.pose = .headTilt; key.frame = Int(t * 2) % 2
        case .stretch: key.pose = .stretch; key.frame = Int(t * 1.5) % 2
        case .spin:
            key.pose = .spin
            key.frame = Int(t * 10) % 4
            if Int(t * 5) % 2 == 1 { key.facingLeft.toggle() }
        case .dig: key.pose = .dig; key.frame = Int(t * 8) % 2
        case .trickPaw: key.pose = .trickPaw; key.frame = Int(t * 4) % 2
        case .cuddle: key.pose = .cuddle; key.frame = Int(now * 1.1) % 2
        }
        return key
    }

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden, !isOut, placed else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let key = spriteKey(now)
        let sprite = book.sprite(key)
        let cx = CGFloat(facingLeft ? DogArtist.width - DogArtist.centerX : DogArtist.centerX)
        let origin = NSPoint(x: (pos.x - cx * ps).rounded(), y: (pos.y - CGFloat(DogArtist.foot) * ps).rounded())
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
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
        panel.updatePassThrough(hitBox: sprite.box, force: isPressing)
    }

    // MARK: - 爱心、星光、Zzz、叫声

    func spawnHearts(_ count: Int) {
        let b = box ?? GridBox(minX: 8, minY: 2, maxX: 28, maxY: 20)
        let midX = CGFloat(b.minX + b.maxX) / 2
        for i in 0..<count {
            particles.append(Particle(kind: .heart, x: midX - 3.5 + .random(in: -5...5), y: CGFloat(b.maxY) - 2,
                                      vx: .random(in: -1.5...1.5), vy: .random(in: 6...9),
                                      age: -CGFloat(i) * 0.18, life: .random(in: 1.0...1.4)))
        }
    }

    func spawnSparkles(_ count: Int) {
        let b = box ?? GridBox(minX: 8, minY: 2, maxX: 28, maxY: 20)
        let midX = CGFloat(b.minX + b.maxX) / 2
        for i in 0..<count {
            particles.append(Particle(kind: .sparkle, x: midX + .random(in: -6...6), y: CGFloat(b.maxY) - 1,
                                      vx: .random(in: -2...2), vy: .random(in: 4...7),
                                      age: -CGFloat(i) * 0.14, life: 0.9))
        }
    }

    private func emitZzz(_ now: CFTimeInterval) {
        guard now >= nextZzzAt, let b = box else { return }
        nextZzzAt = now + 2.2
        let x = facingLeft ? CGFloat(b.minX) - 1 : CGFloat(b.maxX) - 5
        particles.append(Particle(kind: .zzz, x: x, y: CGFloat(b.maxY) - 1,
                                  vx: facingLeft ? -1.2 : 1.2, vy: 2.6, age: 0, life: 2.8))
    }

    private func emitNote() {
        let b = box ?? GridBox(minX: 8, minY: 2, maxX: 28, maxY: 20)
        let x = facingLeft ? CGFloat(b.minX) - 2 : CGFloat(b.maxX) - 3
        particles.append(Particle(kind: .note, x: x, y: CGFloat(b.maxY) - 3,
                                  vx: facingLeft ? -2 : 2, vy: 4, age: 0, life: 1.1))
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

    // MARK: - 鼠标：单击摸它（想出门时就是带它出去），右键弹面板

    func pixelMouseDown(_ view: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
    }

    func pixelMouseDragged(_ view: PixelView, to p: CGPoint) {}

    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        if hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 8 { onClick?(self) }
    }

    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        onRightClick?(self)
    }
}
